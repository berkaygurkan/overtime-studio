# v10.5 D6: ram_dokum.gd'yi gizli masaüstünde, kilitli, BelowNormal çalıştırır; Private + WS örnekler. Log: %TEMP%\ofis_ram\
#   .\tools\ram_dokum.ps1 -Deney baz|bos|logo|msaa|kok [-Mod plaza] [-IlkKat 1] [-Tur 1] [-Bekle 30]
#   .\tools\ram_dokum.ps1 -Exe <mutlak exe> -Mod plaza|serit|bildirim   (referans exe: yalnız Private/WS, 38 sn oturma sonrası)
param([string]$Deney = "baz", [string]$Mod = "plaza", [int]$IlkKat = 0, [int]$Tur = 1, [int]$Bekle = 30, [string]$Exe = "", [string]$LogKlasor = "ofis_ram", [string]$EkAyar = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$klasorLog = Join-Path $env:TEMP $LogKlasor; New-Item -ItemType Directory -Force $klasorLog | Out-Null
$kilit = Join-Path $env:TEMP "overtime_test.kilit"
$bas = Get-Date
while ($true) {
  try { $fs = [System.IO.File]::Open($kilit, 'OpenOrCreate', 'ReadWrite', 'None'); break }
  catch { if (((Get-Date) - $bas).TotalSeconds -gt 1500) { Write-Output "KILIT zaman asimi"; exit 2 }; Start-Sleep -Milliseconds 1500 }
}
try {
  . "$PSScriptRoot\test_kopyasi.ps1"
  . "$PSScriptRoot\gizli_masaustu.ps1"
  $etiket = if ($Exe -ne "") { "exe_$Mod" } else { "${Deney}_${Mod}_kat$IlkKat" }
  $log = Join-Path $klasorLog "${etiket}_t$Tur.log"
  $env:OFIS_TEST = "1"; $env:OFIS_MOD = $Mod; $env:OFIS_ORNEK = "1"; $env:OFIS_DENEY = $Deney; $env:OFIS_DOKUM_BEKLE = "$Bekle"
  if ($IlkKat -eq 1) { $env:OFIS_ILK_KAT = "1" } else { Remove-Item Env:OFIS_ILK_KAT -ErrorAction SilentlyContinue }
  if ($Exe -ne "") { $kok = Start-GizliMasaustu $Exe "" (Split-Path -Parent $Exe) $log }
  else {
    $kopya = Hazirla-TestKopyasi
    if ($EkAyar -ne "") { Add-Content -Path (Join-Path $kopya "override.cfg") -Value ($EkAyar -replace ";", "`n") -Encoding UTF8 }   # deney: ek proje ayarı (ör. "[rendering];gl_compatibility/item_buffer_size=2048")
    $kok = Start-GizliMasaustu $g "--path `"$kopya`" --script res://tools/ram_dokum.gd" $kopya $log
  }
  function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
  function Olc() {
    $pv = 0.0; $ws = 0.0
    foreach ($i in (Agac $kok)) { $q = Get-Process -Id $i -ErrorAction SilentlyContinue; if ($q -and $q.ProcessName -notmatch '^cmd$') { $pv += $q.PrivateMemorySize64; $ws += $q.WorkingSet64 } }
    return @($pv, $ws)
  }
  # düşük öncelik
  foreach ($i in (Agac $kok)) { $q = Get-Process -Id $i -ErrorAction SilentlyContinue; if ($q) { try { $q.PriorityClass = 'BelowNormal' } catch {} } }
  $sonuc = @()
  if ($Exe -ne "") {
    Start-Sleep -Seconds 38
    $o = Olc; $sonuc += "OLC exe $Mod Private={0:N1} MB WS={1:N1} MB" -f ($o[0]/1MB), ($o[1]/1MB)
    Start-Sleep -Seconds 10
    $o = Olc; $sonuc += "OLC exe $Mod(+10sn) Private={0:N1} MB WS={1:N1} MB" -f ($o[0]/1MB), ($o[1]/1MB)
  } else {
    $gorulen = @{}; $t0 = Get-Date
    while (((Get-Date) - $t0).TotalSeconds -lt ($Bekle + 60 + 20 * [int]$env:OFIS_ACKAPA_TUR)) {
      $p = Get-Process -Id $kok -ErrorAction SilentlyContinue
      if (-not $p) { break }
      $satirlar = Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue
      foreach ($s in $satirlar) {
        if ($s -match '^FAZ (\w+)' -and -not $gorulen.ContainsKey($matches[1])) {
          $gorulen[$matches[1]] = 1; $faz = $matches[1]
          Start-Sleep -Seconds 2
          foreach ($i in (Agac $kok)) { $q = Get-Process -Id $i -ErrorAction SilentlyContinue; if ($q) { try { $q.PriorityClass = 'BelowNormal' } catch {} } }
          $o = Olc; $sonuc += "OLC $faz Private={0:N1} MB WS={1:N1} MB" -f ($o[0]/1MB), ($o[1]/1MB)
        }
      }
      Start-Sleep -Milliseconds 400
    }
  }
  foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 500
  $cikti = @("== $etiket tur $Tur ==") + $sonuc
  $cikti | Tee-Object -FilePath (Join-Path $klasorLog "ozet_$etiket.txt") -Append
  if ($Exe -eq "") { Get-Content $log -Encoding UTF8 | Where-Object { $_ -match '^(DENEY|MON|DOKUM|SCRIPT ERROR|ERROR)' } }
} finally { $fs.Close() }
