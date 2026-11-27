# K3 uzun açık kalma (RAM sızıntısı): exe'yi GİZLİ MASAÜSTÜNDE örnek veriyle başlatır, yalnız kendi süreç ağacını örnekler/kapatır.
#   powershell -NoProfile -File tools\uzun_acik.ps1 -Exe C:\...\Overtime.exe [-Saat 8] [-Aralik 600] [-Mod plaza] [-Cikti $env:TEMP\ofis_uzun]
# Kilit ALMAZ (saatlerce diğer testleri bekletmemek için); düşük öncelikte çalışır. Çıktı: olcum.csv + ozet.txt
# Ölçüt (v10.5): ısınmadan sonraki ilk örnek (Aralik sn) ile son örnek arasındaki WS artışı ≤ 10 MB.
param([Parameter(Mandatory)][string]$Exe, [double]$Saat = 8, [int]$Aralik = 600, [string]$Mod = "plaza",
      [string]$Cikti = (Join-Path $env:TEMP "ofis_uzun"))
. "$PSScriptRoot\gizli_masaustu.ps1"
New-Item -ItemType Directory -Force $Cikti | Out-Null
$env:OFIS_TEST = "1"; $env:OFIS_ORNEK = "1"; $env:OFIS_MOD = $Mod
Remove-Item Env:OFIS_ILK_KAT -ErrorAction SilentlyContinue
$csv = Join-Path $Cikti "olcum.csv"; $ozet = Join-Path $Cikti "ozet.txt"
"zaman,dakika,ws_mb,private_mb,cpu_sn" | Out-File $csv -Encoding utf8
$kok = Start-GizliMasaustu $Exe "" (Split-Path -Parent $Exe) (Join-Path $Cikti "uygulama.log")
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
Start-Sleep -Seconds 5
foreach ($i in (Agac $kok)) { try { (Get-Process -Id $i).PriorityClass = 'BelowNormal' } catch {} }
$bas = Get-Date; $son = $bas.AddHours($Saat); $ornekler = @()
while ((Get-Date) -lt $son) {
  Start-Sleep -Seconds $Aralik
  $ws = 0.0; $pr = 0.0; $cpu = 0.0; $canli = $false
  foreach ($i in (Agac $kok)) { $q = Get-Process -Id $i -ErrorAction SilentlyContinue
    if ($q) { $canli = $true; $ws += $q.WorkingSet64; $pr += $q.PrivateMemorySize64; $cpu += $q.TotalProcessorTime.TotalSeconds } }
  $dk = [int]((Get-Date) - $bas).TotalMinutes
  if (-not $canli) { "UYGULAMA KAPANDI ($dk dk)" | Out-File $ozet -Append -Encoding utf8; break }
  $o = [pscustomobject]@{ dk = $dk; ws = $ws / 1MB; pr = $pr / 1MB }
  $ornekler += $o
  "{0},{1},{2:N1},{3:N1},{4:N1}" -f (Get-Date -Format s), $dk, $o.ws, $o.pr, $cpu | Out-File $csv -Append -Encoding utf8
}
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
if ($ornekler.Count -ge 2) {
  $ilk = $ornekler[0]; $sonO = $ornekler[-1]; $tepe = ($ornekler | Measure-Object ws -Maximum).Maximum
  ("UZUN ACIK {0} · {1} örnek · ilk ({2} dk) WS {3:N1} / Private {4:N1} MB · son ({5} dk) WS {6:N1} / Private {7:N1} MB · artış WS {8:N1} MB, Private {9:N1} MB · tepe WS {10:N1}" -f `
    $Mod, $ornekler.Count, $ilk.dk, $ilk.ws, $ilk.pr, $sonO.dk, $sonO.ws, $sonO.pr, ($sonO.ws - $ilk.ws), ($sonO.pr - $ilk.pr), $tepe) | Out-File $ozet -Append -Encoding utf8
}
Get-Content $ozet -Encoding utf8
