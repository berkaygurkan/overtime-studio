# v9.6.1 uygulamalar arası geçiş testi (gizli masaüstü, gerçek mod = hep üstte etkin, sahte APPDATA; kullanıcı dosyalarına dokunmaz).
# Oyun/film profili durum dosyasını tools/pencere_izle/pencere_izle.exe yazar ve Overtime pencerelerini 50 ms'de bir örnekler.
# Kullanım: .\tools\gecis_testi.ps1 -Mod plaza|serit|bildirim -Senaryo tek|spam [-Profil 1|0] [-Exe yol]   (Exe yoksa Godot + proje)
param([string]$Mod = "plaza", [string]$Senaryo = "tek", [int]$Profil = 1, [string]$Exe = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
$T = Join-Path $env:TEMP ("overtime_gecis_" + $Mod + "_" + $Senaryo + "_" + $Profil)
Remove-Item $T -Recurse -Force -ErrorAction SilentlyContinue
$apd = Join-Path $T "appdata"; New-Item -ItemType Directory -Force (Join-Path $apd "Godot\app_userdata\Overtime") | Out-Null
$ayar = @{ mod = $Mod; ust = $true; surum = 9; hosgeldin_goruldu = $true; lejant = $true; oyun_profili = ($Profil -eq 1); x = 300; y = 100 } | ConvertTo-Json
Set-Content (Join-Path $apd "Godot\app_userdata\Overtime\ofis_ayarlar.json") $ayar -Encoding UTF8
$durum = Join-Path $T "tam_ekran_durum.txt"; Set-Content $durum "0 0" -NoNewline
$cikti = Join-Path $T "izle.txt"; $log = Join-Path $T "uygulama.log"
# kilit (aynı anda tek Godot testi)
$kilit = Join-Path $env:TEMP "overtime_test.kilit"
while ($true) { try { $fs = [System.IO.File]::Open($kilit, 'OpenOrCreate', 'ReadWrite', 'None'); break } catch { Start-Sleep -Milliseconds 1500 } }
try {
  . "$PSScriptRoot\gizli_masaustu.ps1"
  $onceki = @{ APPDATA = $env:APPDATA; OFIS_TAM_EKRAN_DOSYA = $env:OFIS_TAM_EKRAN_DOSYA; OFIS_KOK = $env:OFIS_KOK }
  $env:APPDATA = $apd; $env:OFIS_TAM_EKRAN_DOSYA = $durum
  Remove-Item Env:OFIS_TEST -ErrorAction SilentlyContinue; Remove-Item Env:OFIS_ORNEK -ErrorAction SilentlyContinue
  if ($Exe -ne "") { $kok = Start-GizliMasaustu $Exe "" (Split-Path $Exe) $log }
  else { $kok = Start-GizliMasaustu $g "--path `"$proje`"" $proje $log }
  foreach ($k in $onceki.Keys) { if ($onceki[$k]) { Set-Item "Env:$k" $onceki[$k] } else { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } }
  Start-Sleep -Seconds 6
  & "$PSScriptRoot\pencere_izle\pencere_izle.exe" $durum $Senaryo $cikti
  function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
  foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
} finally { $fs.Close() }
Get-Content $cikti -Encoding UTF8
"--- uygulama hataları:"; Get-Content $log -ErrorAction SilentlyContinue | Select-String -Pattern "ERROR|SCRIPT" | Select-Object -First 8
