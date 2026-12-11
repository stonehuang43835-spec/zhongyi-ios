#!/usr/bin/env bash
# 真机/App Store 发布前清理厂商动态框架：
# 1) 去掉第三方 dylib 里的 bitcode（Apple 上传会以 90362/90668 拒绝）
# 2) 修正 Info.plist 的 MinimumOSVersion / CFBundlePackageType 等键
# 只处理动态框架；静态框架（DFUnits/JL_BLEKit/VeepooBleSDK）不能嵌入，必须保持链接。
set -euo pipefail

ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
VENDOR="$ROOT/Vendor"
DYNAMIC=(BluetoothLibrary ABParTool GRDFUSDK JLDialUnit SwiftCBOR ZIPFoundation ZipZap iOSMcuManagerLibrary)

find_framework() {
  local name="$1"
  for dir in "$VENDOR/$name.framework" "$VENDOR/ThirdParty/$name.framework" "$VENDOR/CoolWear/$name.framework"; do
    if [ -d "$dir" ]; then
      echo "$dir"
      return 0
    fi
  done
  return 1
}

strip_bitcode() {
  local bin="$1"
  if ! xcrun --find bitcode_strip >/dev/null 2>&1; then
    echo "warning: bitcode_strip unavailable; leaving $bin"
    return 0
  fi
  local tmp="${bin}.strip"
  cp "$bin" "$tmp"
  if xcrun bitcode_strip -r "$tmp" -o "$bin" >/dev/null 2>&1; then
    rm -f "$tmp"
    echo "stripped bitcode: $(basename "$bin")"
  else
    rm -f "$tmp"
    echo "warning: bitcode_strip failed for $bin"
  fi
}

for name in "${DYNAMIC[@]}"; do
  FW="$(find_framework "$name" || true)"
  if [ -z "${FW:-}" ]; then
    echo "error: $name.framework not found"
    exit 1
  fi
  BIN="$FW/$name"
  PLIST="$FW/Info.plist"
  PB=/usr/libexec/PlistBuddy

  # Info.plist 修正（Apple 90362：MinimumOSVersion 必须 >= 8.0）
  "$PB" -c "Set :MinimumOSVersion 16.0" "$PLIST" 2>/dev/null || \
    "$PB" -c "Add :MinimumOSVersion string 16.0" "$PLIST"
  "$PB" -c "Set :CFBundlePackageType FMWK" "$PLIST" 2>/dev/null || \
    "$PB" -c "Add :CFBundlePackageType string FMWK" "$PLIST"
  "$PB" -c "Set :CFBundleExecutable $name" "$PLIST" 2>/dev/null || \
    "$PB" -c "Add :CFBundleExecutable string $name" "$PLIST"
  "$PB" -c "Set :CFBundleSupportedPlatforms:0 iPhoneOS" "$PLIST" 2>/dev/null || true
  "$PB" -c "Set :DTPlatformName iphoneos" "$PLIST" 2>/dev/null || true
  "$PB" -c "Delete :CFBundleSignature" "$PLIST" 2>/dev/null || true

  if [ -f "$BIN" ]; then
    # 只保留 arm64，去掉 armv7/x86_64 切片，避免 App Store 90747
    ARCHS="$(xcrun lipo -archs "$BIN" 2>/dev/null || true)"
    if [[ "$ARCHS" == *"armv7"* || "$ARCHS" == *"armv7s"* || "$ARCHS" == *"i386"* || "$ARCHS" == *"x86_64"* ]]; then
      if xcrun lipo -thin arm64 "$BIN" -output "$BIN.thin" 2>/dev/null; then
        mv "$BIN.thin" "$BIN"
        echo "thinned arm64: $(basename "$BIN")"
      else
        rm -f "$BIN.thin"
        echo "warning: lipo -thin failed for $BIN"
      fi
    fi
    strip_bitcode "$BIN"
  else
    echo "warning: $BIN missing"
  fi
done

echo "sanitize_vendor_frameworks: OK"
