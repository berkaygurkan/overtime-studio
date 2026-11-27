# Kullanım: .\tools\calistir_v3.ps1 [-Ornek 1] [-Betik res://tools/ekran_goruntusu_v3.gd]
# Pencere ekran dışına taşınır (OFIS_TEST=1), süreç gizli başlatılır, yalnız kendi PID'i beklenir.
param([int]$Ornek = 1, [string]$Betik = "res://tools/ekran_goruntusu_v3.gd", [int]$Zaman = 120)
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
. "$PSScriptRoot/test_adlari.ps1"
$Betik = Cevir-EskiBetikAdi $Betik
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\test_kopyasi.ps1"
$kopya = Hazirla-TestKopyasi
$env:OFIS_TEST = "1"
Remove-Item Env:OFIS_ILK_KAT -ErrorAction SilentlyContinue
if ($Ornek -eq 2) { $env:OFIS_ORNEK = "en" } elseif ($Ornek -eq 1) { $env:OFIS_ORNEK = "1" } else { Remove-Item Env:OFIS_ORNEK -ErrorAction SilentlyContinue }
$log = Join-Path $kopya "shots\son_calisma.log"
# Ayrı, görünmez masaüstünde başlat: pencere kullanıcının ekranına hiç çıkmaz, odak çalmaz.
. "$PSScriptRoot\gizli_masaustu.ps1"
$kokPid = Start-GizliMasaustu $g "--path `"$kopya`" --script $Betik" $kopya $log
$p = Get-Process -Id $kokPid -ErrorAction SilentlyContinue
if ($p -and -not $p.WaitForExit($Zaman * 1000)) {
  # yalnız kendi süreç ağacım (cmd -> godot sarmalayıcı -> godot)
  function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
  foreach ($i in ((Agac $kokPid) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
  Write-Output "ZAMAN ASIMI, PID agaci $kokPid kapatildi"
}
Get-Content $log -Encoding UTF8
Get-Content ($log + ".err") -Encoding UTF8 -ErrorAction SilentlyContinue | Select-Object -First 30

Topla-Goruntuler $kopya
