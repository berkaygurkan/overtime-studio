#!/bin/zsh
# Universal macOS release export + doğrulama. Kullanım: ./build-macos.sh
set -euo pipefail
DIR="${0:A:h}"
cd "$DIR"

GODOT="${OFIS_GODOT:-${GODOT:-}}"
if [[ -z "$GODOT" ]]; then
  for candidate in \
    "/Applications/Godot.app/Contents/MacOS/Godot" \
    "/Applications/Godot4.app/Contents/MacOS/Godot" \
    "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
    if [[ -x "$candidate" ]]; then GODOT="$candidate"; break; fi
  done
fi
if [[ -z "$GODOT" ]] && command -v godot >/dev/null 2>&1; then
  GODOT="$(command -v godot)"
fi
if [[ -z "$GODOT" ]]; then
  for app_dir in ${(f)"$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" 2>/dev/null || true)"}; do
    if [[ -x "$app_dir/Contents/MacOS/Godot" ]]; then GODOT="$app_dir/Contents/MacOS/Godot"; break; fi
  done
fi
if [[ -z "$GODOT" ]]; then
  for candidate in /private/var/folders/*/*/T/opencode/godot-*/Godot.app/Contents/MacOS/Godot(N); do
    if [[ -x "$candidate" ]]; then GODOT="$candidate"; break; fi
  done
fi
if [[ -z "$GODOT" || ! -x "$GODOT" ]]; then
  echo "Godot 4.7.2 bulunamadı. OFIS_GODOT değişkenini ayarla." >&2
  exit 1
fi

"$DIR/tools/mac_derle.sh"
"$GODOT" --headless --path "$DIR" --import
mkdir -p build/Overtime_mac
APP="build/Overtime_mac/unpacked/Overtime.app"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable/macos.zip"
if [[ -f "$TEMPLATES" ]]; then
  "$GODOT" --headless --path "$DIR" --export-release "macOS" build/Overtime_mac/Overtime.zip
  rm -rf build/Overtime_mac/unpacked
  mkdir -p build/Overtime_mac/unpacked
  unzip -qo build/Overtime_mac/Overtime.zip -d build/Overtime_mac/unpacked
elif [[ -d "$APP/Contents/MacOS" ]]; then
  echo "Not: macos.zip şablonu yok; mevcut Overtime.app içi PCK güncelleniyor..."
  "$GODOT" --headless --path "$DIR" --export-pack "macOS" "$APP/Contents/Resources/Overtime.pck"
else
  echo "macOS export şablonu eksik: $TEMPLATES" >&2
  echo "Godot → Editor → Manage Export Templates → 4.7.2 stable" >&2
  exit 1
fi

mkdir -p "$APP/Contents/Frameworks" "$APP/Contents/Resources/addons/mac_pencere/bin"
cp "$DIR/addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib" "$APP/Contents/Frameworks/libmac_pencere.macos.universal.dylib"
cp "$DIR/addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib" "$APP/Contents/Resources/addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib"
cp "$DIR/tools/tam_ekran/tam_ekran" "$APP/Contents/MacOS/tam_ekran"
cp "$DIR/tools/yapistir/yapistir" "$APP/Contents/MacOS/yapistir"
chmod +x "$APP/Contents/MacOS/tam_ekran" "$APP/Contents/MacOS/yapistir"
codesign --force --deep --sign - "$APP"
rm -f build/Overtime_mac/Overtime.zip
ditto -c -k --sequesterRsrc --keepParent "$APP" build/Overtime_mac/Overtime.zip

codesign --verify --deep --strict "$APP"
lipo -archs "$APP/Contents/MacOS/Overtime"
plutil -p "$APP/Contents/Info.plist" | grep -E 'CFBundleIdentifier|LSUIElement|NSHighResolutionCapable'
strings "$APP/Contents/Resources/Overtime.pck" | grep -F -e 'THIRD_PARTY_NOTICES.txt' -e 'Nunito_OFL.txt'

echo "Hazır: $DIR/build/Overtime_mac/Overtime.zip"
echo "Açmak için: open \"$DIR/$APP\""
