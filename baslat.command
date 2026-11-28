#!/bin/zsh
# Overtime kaynaktan çalıştırıcı. Çift tıklayabilir veya Terminal'den ./baslat.command çalıştırabilirsin.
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
  echo "Godot 4.7.2 (standard, .NET değil) bulunamadı."
  echo "İndir: https://godotengine.org/download/archive/"
  echo "Kurduktan sonra OFIS_GODOT=/tam/yol/Godot ./baslat.command"
  read -n 1 -s -r "?Devam etmek için bir tuşa bas…"
  exit 1
fi

if [[ ! -x "$DIR/addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib" || ! -x "$DIR/tools/tam_ekran/tam_ekran" || ! -x "$DIR/tools/yapistir/yapistir" ]]; then
  if command -v clang >/dev/null 2>&1; then
    "$DIR/tools/mac_derle.sh" >/dev/null
  fi
fi

"$GODOT" --headless --path "$DIR" --import
exec "$GODOT" --path "$DIR" "$@"
