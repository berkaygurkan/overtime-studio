#!/bin/zsh
# Overtime macOS yerli araclari ve GDExtension derleyicisi (universal arm64 + x86_64).
set -euo pipefail
DIR="${0:A:h}/.."
cd "$DIR"

mkdir -p addons/mac_pencere/bin

# export_presets.cfg ile aynı alt sınırlar. arm64 için clang en az macOS 11 kullanır.
mac_flags=(-arch arm64 -arch x86_64 -mmacosx-version-min=10.13 -Werror=unguarded-availability-new)

clang "${mac_flags[@]}" -shared -O2 -Wall -Wextra \
  -framework AppKit -framework ApplicationServices -framework QuartzCore \
  -o addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib \
  addons/mac_pencere/mac_pencere.m

clang "${mac_flags[@]}" -O2 -Wall -Wextra \
  -framework AppKit -framework CoreGraphics \
  -o tools/tam_ekran/tam_ekran \
  tools/tam_ekran/tam_ekran.m

clang "${mac_flags[@]}" -O2 -Wall -Wextra \
  -framework AppKit -framework ApplicationServices -framework Carbon \
  -o tools/yapistir/yapistir \
  tools/yapistir/yapistir.m

./tools/tam_ekran/tam_ekran --oz-test
lipo -archs addons/mac_pencere/bin/libmac_pencere.macos.universal.dylib
lipo -archs tools/tam_ekran/tam_ekran
lipo -archs tools/yapistir/yapistir
