# Test yardımcısı: CPU yükü altında bir betiği çalıştırır (v9a, sentetik tıklama yarışı araştırması). YALNIZ kendi başlattığı iş süreçlerini durdurur.
# Kullanım: powershell -NoProfile -File tools\yuk_altinda.ps1 -Betik "tools\gorev_gizle_test.ps1" -Arg "-Gercek 1" [-Is 12] [-Eski 1]
param([string]$Betik, [string]$Arg = "", [int]$Is = 0, [int]$Eski = 0)
if ($Is -le 0) { $Is = [Environment]::ProcessorCount }
$jobs = 1..$Is | ForEach-Object { Start-Job -ScriptBlock { $x = 1.0; while ($true) { for ($i = 0; $i -lt 200000; $i++) { $x = $x * 1.0000001 } } } }
if ($Eski -eq 1) { $env:OFIS_PROBE_ESKI = "1" } else { Remove-Item Env:OFIS_PROBE_ESKI -ErrorAction SilentlyContinue }
try { Invoke-Expression "& `"$PSScriptRoot\..\$Betik`" $Arg" } finally { $jobs | Stop-Job -ErrorAction SilentlyContinue; $jobs | Remove-Job -Force -ErrorAction SilentlyContinue; Remove-Item Env:OFIS_PROBE_ESKI -ErrorAction SilentlyContinue }
