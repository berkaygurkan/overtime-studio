# Test koşuları için projenin geçici kopyasını hazırlar ve içine override.cfg yazar.
# Neden: Godot penceresi açılırken odağı çalıyordu (kullanıcının tam ekran oyunu alt-tab oluyordu).
# --position ve kod içi taşıma pencere OLUŞTUKTAN sonra işliyor; override.cfg ise pencere oluşmadan uygulanır:
# odak almaz (no_focus), ekran dışında doğar, hep üstte değildir. Gerçek projeye override.cfg YAZILMAZ.
# Kullanım (dot-source):  . "$PSScriptRoot\test_kopyasi.ps1";  $kopya = Hazirla-TestKopyasi;  ...;  Topla-Goruntuler $kopya
function Hazirla-TestKopyasi {
  $proje = Split-Path -Parent $PSScriptRoot
  $kopya = Join-Path $env:TEMP "ofis_test_kopyasi"
  # shots/ ve build/ kopyalanmaz; .godot (içe aktarma önbelleği) kopyalanır
  robocopy $proje $kopya /MIR /XD shots build .git /NFL /NDL /NJH /NJS /NP | Out-Null
  $cfg = @"
[display]

window/size/no_focus=true
window/size/always_on_top=false
window/size/initial_position_type=0
window/size/initial_position=Vector2i(-6000, -6000)
window/energy_saving/keep_screen_on=false
"@
  Set-Content -Path (Join-Path $kopya "override.cfg") -Value $cfg -Encoding UTF8
  New-Item -ItemType Directory -Force (Join-Path $kopya "shots") | Out-Null
  return $kopya
}

function Topla-Goruntuler([string]$kopya) {
  $proje = Split-Path -Parent $PSScriptRoot
  robocopy (Join-Path $kopya "shots") (Join-Path $proje "shots") /E /NFL /NDL /NJH /NJS /NP | Out-Null
}
