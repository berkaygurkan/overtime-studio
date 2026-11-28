# v10.4 temiz makine ilk açılış testi: dağıtım exe'si ilk açılışta hiçbir AYAR dosyasına yazmamalı.
# Gizli masaüstü, boş sahte APPDATA (kullanıcının user:// klasörüne ve puantaj önbelleğine dokunmaz), OFIS_TEST YOK (gerçek açılış yolu).
# Okunan veri: gerçek ~/.claude (salt okunur). Ölçülen: sahte APPDATA altında oluşan dosyalar, exe klasörü (öncesi/sonrası özet), ~/.claude/settings.json.
# Kullanım: .\tools\ilk_acilis_testi.ps1 -Exe <mutlak yol>\Overtime.exe [-Sure 25]
param([Parameter(Mandatory = $true)][string]$Exe, [int]$Sure = 25)
$Exe = (Resolve-Path $Exe).Path
$T = Join-Path $env:TEMP "overtime_ilk_acilis"
Remove-Item $T -Recurse -Force -ErrorAction SilentlyContinue
$apd = Join-Path $T "appdata"; New-Item -ItemType Directory -Force $apd | Out-Null
$log = Join-Path $T "uygulama.log"
$exeKlasor = Split-Path $Exe
function Ozet($k) { Get-ChildItem $k -Recurse -File | ForEach-Object { "{0}|{1}" -f $_.FullName.Substring($k.Length), (Get-FileHash $_.FullName -Algorithm SHA256).Hash } }
$exeOnce = Ozet $exeKlasor
$settings = Join-Path $env:USERPROFILE ".claude\settings.json"
$setOnce = if (Test-Path $settings) { (Get-FileHash $settings).Hash } else { "YOK" }
$kilit = Join-Path $env:TEMP "overtime_test.kilit"
while ($true) { try { $fs = [System.IO.File]::Open($kilit, 'OpenOrCreate', 'ReadWrite', 'None'); break } catch { Start-Sleep -Milliseconds 1500 } }
try {
  . "$PSScriptRoot\gizli_masaustu.ps1"
  $onceki = @{ APPDATA = $env:APPDATA; OFIS_TEST = $env:OFIS_TEST; OFIS_ORNEK = $env:OFIS_ORNEK; OFIS_DIL = $env:OFIS_DIL }
  $env:APPDATA = $apd
  Remove-Item Env:OFIS_TEST, Env:OFIS_ORNEK, Env:OFIS_DIL -ErrorAction SilentlyContinue
  $kok = Start-GizliMasaustu $Exe "" $exeKlasor $log
  foreach ($k in $onceki.Keys) { if ($onceki[$k]) { Set-Item "Env:$k" $onceki[$k] } else { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } }
  Start-Sleep -Seconds $Sure
  function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
  foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Seconds 1
} finally { $fs.Close() }
"--- sahte APPDATA altında oluşan dosyalar:"
$dosyalar = Get-ChildItem $apd -Recurse -File -ErrorAction SilentlyContinue
foreach ($d in $dosyalar) { "  {0} ({1} B)" -f $d.FullName.Substring($apd.Length), $d.Length }
# Ayar dosyası = app_userdata/Overtime kökündeki .json/.cfg (puantaj/, logo önbelleği, hook_kopru yedeği ve godot günlükleri hariç).
# ofis_durum.json ayar değil, uygulama durumudur (v10.4: Isimler ad/masa numaraları; puantaj önbelleği gibi) — ayrı satırda raporlanır.
$durum = @($dosyalar | Where-Object { $_.DirectoryName -like "*\app_userdata\Overtime" -and $_.Name -eq 'ofis_durum.json' })
$ayar = @($dosyalar | Where-Object { $_.DirectoryName -like "*\app_userdata\Overtime" -and $_.Extension -in '.json', '.cfg' -and $_.Name -ne 'ofis_durum.json' })
"DURUM_DOSYASI: $($durum.Count)"
$exeSonra = Ozet $exeKlasor
$exeFark = @(Compare-Object @($exeOnce) @($exeSonra)).Count
$setSonra = if (Test-Path $settings) { (Get-FileHash $settings).Hash } else { "YOK" }
"AYAR_DOSYASI: $($ayar.Count) $(($ayar | ForEach-Object Name) -join ', ')"
"EXE_KLASORU_FARK: $exeFark"
"CLAUDE_SETTINGS: once=$setOnce sonra=$setSonra"
"--- uygulama hataları:"; Get-Content $log -ErrorAction SilentlyContinue | Select-String -Pattern "SCRIPT ERROR|USER ERROR" | Select-Object -First 8
$ok = ($ayar.Count -eq 0) -and ($exeFark -eq 0) -and ($setOnce -eq $setSonra)
"SONUC: " + $(if ($ok) { "TAMAM" } else { "BASARISIZ" })
