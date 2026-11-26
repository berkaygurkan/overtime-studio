# Performans ölçümü: GİZLİ MASAÜSTÜNDE (tools/gizli_masaustu.ps1) başlatır; yalnız KENDİ süreç ağacını (PID + çocukları) ölçer/kapatır.
# Ada göre asla kapatmaz. Pencere kullanıcının ekranına çıkmaz, odak çalmaz.
#   .\tools\perf_v3.ps1 -Ornek 1 -Mod plaza      (plaza, örnek veri)
#   .\tools\perf_v3.ps1 -Ornek 0 -Mod serit      (şerit, gerçek veri)   |  -Mod bildirim  |  -Ofis 1 (plaza, ofis katı)
param([int]$Ornek = 1, [int]$Ofis = 0, [string]$Mod = "plaza", [int]$Sure = 30, [int]$Isinma = 8, [string]$Exe = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\test_kopyasi.ps1"
. "$PSScriptRoot\gizli_masaustu.ps1"
$kopya = Hazirla-TestKopyasi
$env:OFIS_TEST = "1"
$env:OFIS_MOD = $Mod
if ($Ornek -eq 1) { $env:OFIS_ORNEK = "1" } else { Remove-Item Env:OFIS_ORNEK -ErrorAction SilentlyContinue }
if ($Ofis -eq 1) { $env:OFIS_ILK_KAT = "1" } else { Remove-Item Env:OFIS_ILK_KAT -ErrorAction SilentlyContinue }
$log = Join-Path $kopya "shots\perf.log"
if ($Exe -ne "") { $kok = Start-GizliMasaustu $Exe "" (Split-Path -Parent $Exe) $log }
else { $kok = Start-GizliMasaustu $g "--path `"$kopya`"" $kopya $log }
function Agac($id) {
  $ids = @($id)
  $cocuk = Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue
  foreach ($c in $cocuk) { $ids += Agac $c.ProcessId }
  return $ids
}
function Olc() {
  $cpu = 0.0; $ws = 0.0; $tepe = 0.0
  foreach ($i in (Agac $kok)) {
    $q = Get-Process -Id $i -ErrorAction SilentlyContinue
    if ($q) { $cpu += $q.TotalProcessorTime.TotalSeconds; $ws += $q.WorkingSet64; $tepe += $q.PeakWorkingSet64 }
  }
  return @($cpu, $ws, $tepe)
}
Start-Sleep -Seconds $Isinma
$a = Olc; $t0 = Get-Date
Start-Sleep -Seconds $Sure
$b = Olc; $t1 = Get-Date
$dt = ($t1 - $t0).TotalSeconds
$cpuYuzde = 100.0 * ($b[0] - $a[0]) / $dt
"{0} {1}{2}: CPU %{3:N2} (tek çekirdek) | RAM {4:N0} MB | tepe {5:N0} MB | PID {6}" -f ($(if ($Ornek -eq 1) {"örnek"} else {"gerçek"})), $Mod, ($(if ($Ofis -eq 1) {"+ofis"} else {""})), $cpuYuzde, ($b[1] / 1MB), ($b[2] / 1MB), $kok
# yalnız kendi ağacımı kapat
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
