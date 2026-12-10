#!/bin/bash
# release.sh — 发布一个 Compositor Intel 版本到本地更新源
#
# 用法:  ./release.sh <版本号> <build号>
# 例:    ./release.sh 1.9.3-intel 89
#
# 流程: 重建 App → 打包 zip → EdDSA 签名 → 生成 appcast.xml → 安装到 /Applications
# 回滚: 更新源目录内保留全部历史 zip；删掉目录即清空更新历史
set -euo pipefail

BASE="$(cd "$(dirname "$0")" && pwd)"
VERSION="${1:?用法: ./release.sh <版本号> <build号>}"
BUILD="${2:?用法: ./release.sh <版本号> <build号>}"
FEED_DIR="/Users/deanzhao/Library/Containers/com.wonderassembly.compositor/Data/Library/CompositorIntelUpdates"
APP="$BASE/out/Compositor.app"
ZIP_NAME="Compositor-${VERSION}.zip"
ZIP="$FEED_DIR/$ZIP_NAME"

mkdir -p "$FEED_DIR"

if [ "${SKIP_BUILD:-0}" = "1" ]; then
  echo "==> [1/5] 跳过重建（SKIP_BUILD=1，复用 out/ 中已有产物）"
  [ -x "$APP/Contents/MacOS/Compositor" ] || { echo "❌ out/ 中无可执行文件，无法跳过编译"; exit 1; }
  echo "    现有产物版本：$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null) / build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist" 2>/dev/null)"
else
  echo "==> [1/5] 重建 $VERSION (build $BUILD)"
  APP_VERSION="$VERSION" APP_BUILD="$BUILD" "$BASE/build.sh" | tail -4
fi

echo "==> [2/5] 打包 zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
SIZE=$(stat -f%z "$ZIP")
echo "    $ZIP_NAME  ($(du -h "$ZIP" | cut -f1))"

echo "==> [3/5] EdDSA 签名"
SIGN_OUT=$("$BASE/thirdparty/bin/sign_update" "$ZIP" 2>&1)
echo "    $SIGN_OUT"
SIGNATURE=$(echo "$SIGN_OUT" | grep -o 'edSignature="[^"]*"' | sed 's/edSignature="//;s/"//')
if [ -z "$SIGNATURE" ]; then echo "❌ 签名失败"; exit 1; fi

echo "==> [4/5] 生成 appcast.xml"
python3 - "$FEED_DIR" "$ZIP_NAME" "$SIZE" "$SIGNATURE" "$VERSION" "$BUILD" <<'PY'
import sys, os, datetime
feed, zname, size, sig, ver, bld = sys.argv[1:7]
ns = 'http://www.andymatuschak.org/xml-namespaces/sparkle'
xml = ['<?xml version="1.0" encoding="utf-8"?>',
       '<rss version="2.0" xmlns:sparkle="%s">' % ns,
       '  <channel>',
       '    <title>Compositor Intel</title>',
       '    <link>file://%s</link>' % feed,
       '    <description>Intel build update feed</description>',
       '    <language>zh</language>',
       '    <item>',
       '      <title>%s</title>' % ver,
       '      <pubDate>%s</pubDate>' % datetime.datetime.now().strftime('%a, %d %b %Y %H:%M:%S +0800'),
       '      <sparkle:version>%s</sparkle:version>' % bld,
       '      <sparkle:shortVersionString>%s</sparkle:shortVersionString>' % ver,
       '      <sparkle:minimumSystemVersion>15.6</sparkle:minimumSystemVersion>',
       '      <enclosure url="file://%s/%s" length="%s" type="application/octet-stream" sparkle:edSignature="%s"/>' % (feed, zname, size, sig),
       '    </item>',
       '  </channel>',
       '</rss>', '']
open(os.path.join(feed, 'appcast.xml'), 'w').write('\n'.join(xml))
print('    appcast.xml 已更新（%s / build %s）' % (ver, bld))
PY

if [ "${SKIP_INSTALL:-0}" = "1" ]; then
  echo "==> [5/5] 跳过安装（SKIP_INSTALL=1，用于测试升级链路）"
else
  echo "==> [5/5] 安装到 /Applications"
  rm -rf "/Applications/Compositor (Intel).app"
  ditto --norsrc --noextattr "$APP" "/Applications/Compositor (Intel).app"
  codesign --verify "/Applications/Compositor (Intel).app" 2>&1 | tail -1
fi

echo
echo "✅ 已发布 $VERSION (build $BUILD)"
echo "   更新源: $FEED_DIR"
echo "   安装包: $ZIP_NAME"
