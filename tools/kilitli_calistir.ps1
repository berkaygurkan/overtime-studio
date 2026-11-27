# Aynı anda tek Godot test süreci (RAM + ortak %TEMP%\ofis_test_kopyasi). calistir_v3.ps1'i kilitle sarar.
# Kullanım: .\tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_plaza_cila.gd [-Zaman 180]
param([int]$Ornek = 1, [string]$Betik = "res://tools/ekran_goruntusu_v3.gd", [int]$Zaman = 120)
. "$PSScriptRoot/test_adlari.ps1"
$Betik = Cevir-EskiBetikAdi $Betik
$kilit = Join-Path $env:TEMP "overtime_test.kilit"
$bas = Get-Date
while ($true) {
  try {
    $fs = [System.IO.File]::Open($kilit, 'OpenOrCreate', 'ReadWrite', 'None')
    break
  } catch {
    if (((Get-Date) - $bas).TotalSeconds -gt 900) { Write-Output "KILIT: 15 dk beklendi, vazgecildi"; exit 2 }
    Start-Sleep -Milliseconds 1500
  }
}
try {
  & "$PSScriptRoot\calistir_v3.ps1" -Ornek $Ornek -Betik $Betik -Zaman $Zaman
} finally {
  $fs.Close()
}
