#!/bin/bash
# build.sh — Compositor 本机移植实验构建脚本
# 目标平台：x86_64 (Intel) / macOS 15.6+
# 用途：在未安装完整 Xcode 的机器上，用 CLT + macOS 26 SDK 手工构建 Compositor.app
# 生成时间：2026-12-08
# 回滚：删除 out/ 与 build/ 即恢复，不影响系统

set -euo pipefail

BASE="$(cd "$(dirname "$0")" && pwd)"
# 源码根自适应：本仓库若把上游放在 src/ 子目录就用它，否则视为仓库根（fork 结构）
if [ -d "$BASE/src/Compositor" ]; then SRC="$BASE/src"; else SRC="$BASE"; fi
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
OBJ="$BASE/build/obj"
APP="$BASE/out/Compositor.app"
TARGET=x86_64-apple-macos15.6
BUNDLE_ID=com.wonderassembly.compositor
SWIFT_OPT="${SWIFT_OPT:--Onone}"
C_OPT="${C_OPT:--O2}"
# 版本号默认取自本仓库内上游的 MARKETING_VERSION，避免源码升级后版本号与产物不一致
_UP_VER=$(grep -m1 'MARKETING_VERSION = ' "$SRC/Compositor.xcodeproj/project.pbxproj" 2>/dev/null \
          | sed 's/.*= \(.*\);/\1/' | tr -d ' ')
APP_VERSION="${APP_VERSION:-${_UP_VER:-1.9.2}-intel}"
APP_BUILD="${APP_BUILD:-$(date +%y%m%d%H)}"
FEED_DIR="/Users/deanzhao/Library/Containers/com.wonderassembly.compositor/Data/Library/CompositorIntelUpdates"

echo "==> SDK: $SDK"
echo "==> 目标: $TARGET"
echo "==> Swift 优化: $SWIFT_OPT / C 优化: $C_OPT"

rm -rf "$OBJ"; mkdir -p "$OBJ"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# ---------- 1. 编译 C（应用自身 + libwebp） ----------
echo "==> [1/5] 编译 C 源文件"
count=0
while IFS= read -r -d '' f; do
  rel="${f#$SRC/}"
  oname="$(echo "$rel" | tr '/' '_' | sed 's/\.c$/.o/')"
  clang -c "$f" -o "$OBJ/$oname" \
    -isysroot "$SDK" -target "$TARGET" "$C_OPT" \
    -I "$SRC/Compositor" \
    -I "$SRC/Compositor/ThirdParty/libwebp" \
    -I "$SRC/Compositor/ThirdParty/libwebp/src" \
    -DNDEBUG -fno-strict-aliasing \
    -U__SSE2__ -U__SSE4_1__ -U__AVX2__ \
    2>>"$BASE/build/clang.log" || { echo "❌ C 编译失败: $rel"; tail -5 "$BASE/build/clang.log"; exit 1; }
  count=$((count+1))
done < <(find "$SRC/Compositor" -name '*.c' -print0)
echo "    C 文件: $count 个"

# ---------- 2. 编译并链接 Swift ----------
echo "==> [2/5] 编译 Swift 并链接（319 文件，需数分钟）"
find "$SRC/Compositor" -name '*.swift' -print0 | xargs -0 swiftc \
  -o "$APP/Contents/MacOS/Compositor" \
  "$OBJ"/*.o \
  -sdk "$SDK" -target "$TARGET" -swift-version 5 "$SWIFT_OPT" \
  -default-isolation MainActor \
  -enable-upcoming-feature MemberImportVisibility \
  -module-name Compositor \
  -F "$BASE/thirdparty" -framework Sparkle \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  -import-objc-header "$SRC/Compositor/Compositor-Bridging-Header.h" \
  -Xcc -I"$SRC/Compositor" -Xcc -I"$SRC/Compositor/ThirdParty/libwebp" \
  -framework AppKit -framework SwiftUI -framework Metal -framework MetalKit \
  -framework CoreImage -framework CoreGraphics -framework QuartzCore \
  -framework AVFoundation -framework Accelerate -framework Vision -framework CoreML \
  -framework ColorSync -framework Carbon -framework ImageIO \
  -framework CryptoKit -framework UniformTypeIdentifiers -framework CoreText \
  -framework Foundation \
  2>&1 | tail -20
[ -x "$APP/Contents/MacOS/Compositor" ] || { echo "❌ 链接失败"; exit 1; }
echo "    可执行文件: $(du -h "$APP/Contents/MacOS/Compositor" | cut -f1)"

# ---------- 2.8 嵌入 Sparkle 框架 ----------
echo "==> [2.8/5] 嵌入 Sparkle.framework"
mkdir -p "$APP/Contents/Frameworks"
ditto --norsrc --noextattr "$BASE/thirdparty/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework" \
  && echo "    Sparkle.framework 已嵌入"

# ---------- 3. 编译 MCP 服务器 ----------
echo "==> [2.5/5] 编译 compositor-mcp（MCP 服务器，随 App 分发）"
swiftc -O -o "$APP/Contents/MacOS/compositor-mcp" "$SRC/CompositorMCP/main.swift" \
  -sdk "$SDK" -target "$TARGET" -swift-version 5 -framework Foundation \
  2>&1 | tail -5
[ -x "$APP/Contents/MacOS/compositor-mcp" ] && echo "    compositor-mcp 已生成" || echo "    ⚠️ MCP 编译失败"

# ---------- 3. Info.plist ----------
echo "==> [3/5] 生成 Info.plist"
python3 - "$SRC/Config/Info.plist" "$APP/Contents/Info.plist" "$BUNDLE_ID" "$APP_VERSION" "$APP_BUILD" "$FEED_DIR" <<'PY'
import plistlib, sys
src, dst, bid, ver, bld, feed = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5], sys.argv[6]
with open(src, 'rb') as f:
    d = plistlib.load(f)
d.update({
    'CFBundleExecutable': 'Compositor',
    'CFBundleIdentifier': bid,
    'CFBundleName': 'Compositor',
    'CFBundleDisplayName': 'Compositor (Intel)',
    'CFBundlePackageType': 'APPL',
    'CFBundleInfoDictionaryVersion': '6.0',
    'CFBundleShortVersionString': ver,
    'CFBundleVersion': str(bld),
    'LSMinimumSystemVersion': '15.6',
    'NSPrincipalClass': 'NSApplication',
    'NSHighResolutionCapable': True,
    'CFBundleIconFile': 'AppIcon',
    'CFBundleLocalizations': ['en', 'zh-Hans'],
    'LSApplicationCategoryType': 'public.app-category.graphics-design',
    'SUPublicEDKey': '2p21TDSmJF2YS+JZnxPmZ1WKqbsc5XUr2FcGysFZ05Y=',
    'SUFeedURL': 'file://' + feed + '/appcast.xml',
    'SUEnableAutomaticChecks': False,
})
with open(dst, 'wb') as f:
    plistlib.dump(d, f)
print(f'    Info.plist 已生成（{ver} / build {bld}）')
PY

# ---------- 4. 资源 ----------
echo "==> [4/5] 拷贝资源"
cp "$SRC/Compositor/Resources/"*.bin "$APP/Contents/Resources/" 2>/dev/null || echo "    (无 .bin 资源)"
# 中文本地化（zh-Hans.lproj/Localizable.strings）—— SwiftUI 的 Text/Button/Label
# 字面量本身就是 LocalizedStringKey，bundle 内放对应语言即可生效，无需改源码
if [ -d "$SRC/zh-Hans.lproj" ]; then
  cp -R "$SRC/zh-Hans.lproj" "$APP/Contents/Resources/"
  _ZH_N=$(grep -c ' = ' "$SRC/zh-Hans.lproj/Localizable.strings" 2>/dev/null || echo 0)
  echo "    中文本地化已打包（${_ZH_N} 条）"
fi

# 应用图标：无 actool 时用 iconutil 从 xcassets 的 PNG 手工合成 .icns
ICONSET="$SRC/Compositor/Assets.xcassets/AppIcon.appiconset"
if [ -d "$ICONSET" ]; then
  rm -rf /tmp/AppIcon.iconset && mkdir -p /tmp/AppIcon.iconset
  cp "$ICONSET/app-icon-16.png"   /tmp/AppIcon.iconset/icon_16x16.png
  cp "$ICONSET/app-icon-32.png"   /tmp/AppIcon.iconset/icon_16x16@2x.png
  cp "$ICONSET/app-icon-32.png"   /tmp/AppIcon.iconset/icon_32x32.png
  cp "$ICONSET/app-icon-64.png"   /tmp/AppIcon.iconset/icon_32x32@2x.png
  cp "$ICONSET/app-icon-128.png"  /tmp/AppIcon.iconset/icon_128x128.png
  cp "$ICONSET/app-icon-256.png"  /tmp/AppIcon.iconset/icon_128x128@2x.png
  cp "$ICONSET/app-icon-256.png"  /tmp/AppIcon.iconset/icon_256x256.png
  cp "$ICONSET/app-icon-512.png"  /tmp/AppIcon.iconset/icon_256x256@2x.png
  cp "$ICONSET/app-icon-512.png"  /tmp/AppIcon.iconset/icon_512x512.png
  cp "$ICONSET/app-icon-1024.png" /tmp/AppIcon.iconset/icon_512x512@2x.png
  iconutil -c icns /tmp/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns" \
    && echo "    AppIcon.icns 已生成（1024px）" || echo "    ⚠️ 图标生成失败"
fi

# ---------- 5. 签名 ----------
echo "==> [5/5] ad-hoc 签名（经本地路径中转，规避 iCloud 扩展属性）"
sed "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$BUNDLE_ID/g" "$SRC/Config/Compositor.entitlements" > "$BASE/build/ent.plist"
rm -rf /tmp/csign && mkdir -p /tmp/csign
ditto --norsrc --noextattr "$APP" /tmp/csign/Compositor.app
# 嵌套可执行文件（compositor-mcp）必须先单独签名，否则整体签名会被拒绝
for bin in /tmp/csign/Compositor.app/Contents/MacOS/*; do
  case "$(basename "$bin")" in
    Compositor) ;;
    *) [ -f "$bin" ] && codesign --force --sign - --timestamp=none "$bin" 2>&1 | tail -1 ;;
  esac
done
# Sparkle.framework 内部组件需自下而上重签（官方签名在 ad-hoc 宿主下不成立）
FW=/tmp/csign/Compositor.app/Contents/Frameworks/Sparkle.framework
if [ -d "$FW" ]; then
  for xpc in "$FW"/Versions/B/XPCServices/*.xpc; do
    [ -e "$xpc" ] && codesign --force --sign - --timestamp=none "$xpc" 2>&1 | tail -1
  done
  codesign --force --sign - --timestamp=none "$FW/Versions/B/Updater.app" 2>&1 | tail -1
  codesign --force --sign - --timestamp=none "$FW/Versions/B/Autoupdate" 2>&1 | tail -1
  codesign --force --sign - --timestamp=none "$FW" 2>&1 | tail -1
fi
codesign --force --sign - --timestamp=none --entitlements "$BASE/build/ent.plist" /tmp/csign/Compositor.app 2>&1 | tail -2
rm -rf "$APP"
ditto --norsrc --noextattr /tmp/csign/Compositor.app "$APP"
codesign --verify --verbose "$APP" 2>&1 | tail -2

echo
echo "✅ 构建完成：$APP"
echo "   启动：open \"$APP\""
