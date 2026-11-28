#!/bin/zsh
# Headless testler. Kullanım: ./test-headless.sh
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

if [[ ! -f "$DIR/addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib" || ! -x "$DIR/tools/tam_ekran/tam_ekran" || ! -x "$DIR/tools/yapistir/yapistir" ]]; then
  if command -v clang >/dev/null 2>&1; then
    "$DIR/tools/mac_derle.sh" >/dev/null
  fi
fi

"$GODOT" --headless --path "$DIR" --import
export OFIS_KISISEL=0 OFIS_TEST=1

"$GODOT" --headless --path "$DIR" --script res://tests/test_okuyucu.gd
"$GODOT" --headless --path "$DIR" --script res://tests/test_puantaj.gd
"$GODOT" --headless --path "$DIR" --script res://tests/test_yogunluk.gd
"$GODOT" --headless --path "$DIR" --script res://tools/test_olaylar.gd
OFIS_ORNEK=1 "$GODOT" --headless --path "$DIR" --script res://tools/test_oyun_profili.gd

for test in tests/test_ilk_acilis.gd tests/test_saglik.gd tests/test_saglik_fikstur.gd tests/test_suruyor.gd tests/test_tanilama.gd tests/test_ada_olay.gd; do
  if [[ -f "$DIR/$test" ]]; then
    "$GODOT" --headless --path "$DIR" --script "res://$test"
  fi
done

"$GODOT" --headless --path "$DIR" --script res://tools/dil_denetim.gd
