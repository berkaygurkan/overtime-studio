# K2 pencereli matris (v10.5): her koşu kilitli_calistir.ps1 ile gizli masaüstünde, sırayla.
# Kullanım (arka planda): powershell -NoProfile -File tools\k2_matris.ps1 [-Cikti $env:TEMP\ofis_k2_v105] [-Yalniz plaza_cila,menu_hook]
# Çıktı: <Cikti>\NN_<betik>_o<ornek>_<dil>.log + ozet.txt ("SONUC: N kontrol, M basarisiz" satırlarından).
# Beklenen sayılar v10.7 (2.219 kontrol, 33 koşu; v10.6: 2.098 / 32; v10.5: 2.090; v10.4: 2.125); fark varsa ozet'te "FARK" yazar.
param([string]$Cikti = (Join-Path $env:TEMP "ofis_k2"), [string[]]$Yalniz = @(), [int]$Zaman = 360)
New-Item -ItemType Directory -Force $Cikti | Out-Null
# betik (res://tools/<ad>.gd), ornek, dil, beklenen kontrol
$matris = @(
  @("ekran_menu_hook", 1, "tr", 21), @("ekran_menu_hook", 2, "en", 21),
  @("ekran_plaza_saglik", 1, "tr", 13), @("ekran_plaza_saglik", 2, "en", 13),
  @("ekran_pano_token", 1, "tr", 99), @("ekran_pano_token", 2, "en", 102),
  @("ekran_detay_rol", 1, "tr", 33), @("ekran_detay_rol", 2, "en", 33),
  @("ekran_detay_zincir", 1, "tr", 67), @("ekran_detay_zincir", 2, "tr", 69),
  @("ekran_detay_zincir", 1, "en", 67), @("ekran_detay_zincir", 2, "en", 69),
  @("ekran_ofis_zincir", 1, "tr", 27), @("ekran_ofis_zincir", 2, "en", 35),
  @("ekran_plaza_direktor", 1, "tr", 115), @("ekran_plaza_direktor", 2, "en", 115),
  @("ekran_ofis_direktor", 2, "tr", 38), @("ekran_ofis_direktor", 2, "en", 38),
  @("ekran_plaza_cila", 1, "tr", 92), @("ekran_plaza_cila", 1, "en", 92),
  @("ekran_menu_duzenle", 1, "tr", 108), @("ekran_menu_duzenle", 1, "en", 114),
  @("ekran_detay_metin", 1, "tr", 48), @("ekran_serit_cila", 1, "tr", 40),
  @("ekran_ofis_duzenle", 1, "tr", 67), @("ekran_bildirim_tikla", 1, "tr", 36),
  @("ekran_detay_cevap", 1, "tr", 29), @("ekran_pano_puantaj", 1, "tr", 151),
  @("ekran_bildirim_olay", 1, "tr", 93), @("ekran_bildirim_olay", 2, "en", 93), @("ekran_serit_gezinme", 1, "tr", 103),
  @("ekran_menu_dugme", 1, "tr", 74), @("ekran_plaza_gorunum", 1, "tr", 104)
)
$ozet = Join-Path $Cikti "ozet.txt"
"K2 matris $(Get-Date -Format s)" | Out-File $ozet -Encoding utf8
$topK = 0; $topB = 0; $kosu = 0; $fark = 0; $no = 0
$eskiDil = $env:OFIS_DIL
foreach ($m in $matris) {
  $no++
  $ad, $ornek, $dil, $bek = $m
  if ($Yalniz.Count -gt 0 -and -not ($Yalniz -contains $ad)) { continue }
  $env:OFIS_DIL = $dil
  $log = Join-Path $Cikti ("{0:D2}_{1}_o{2}_{3}.log" -f $no, $ad, $ornek, $dil)
  $bas = Get-Date
  & "$PSScriptRoot\kilitli_calistir.ps1" -Ornek $ornek -Betik "res://tools/$ad.gd" -Zaman $Zaman *> $log
  $sn = [int]((Get-Date) - $bas).TotalSeconds
  $satir = Select-String -Path $log -Pattern "SONUC: (\d+) kontrol, (\d+) basarisiz" | Select-Object -Last 1
  $kosu++
  if (-not $satir) {
    # eski biçim (ekran_menu_dugme / v6): "OZET: 71/71 kontrol tamam"
    $oz = Select-String -Path $log -Pattern "OZET: (\d+)/(\d+) kontrol" | Select-Object -Last 1
    if ($oz) { $g = [int]$oz.Matches[0].Groups[1].Value; $t = [int]$oz.Matches[0].Groups[2].Value
      $k = $t; $b = $t - $g; $topK += $k; $topB += $b
      $not = if ($k -ne $bek) { $fark++; " FARK (beklenen $bek)" } else { "" }
      "{0:D2} {1} o{2} {3}: {4}/{5}{6} · {7} sn" -f $no, $ad, $ornek, $dil, $k, $b, $not, $sn | Out-File $ozet -Append -Encoding utf8
      continue }
  }
  if ($satir) {
    $k = [int]$satir.Matches[0].Groups[1].Value; $b = [int]$satir.Matches[0].Groups[2].Value
    $topK += $k; $topB += $b
    $not = if ($k -ne $bek) { $fark++; " FARK (beklenen $bek)" } else { "" }
    "{0:D2} {1} o{2} {3}: {4}/{5}{6} · {7} sn" -f $no, $ad, $ornek, $dil, $k, $b, $not, $sn | Out-File $ozet -Append -Encoding utf8
  } else {
    $topB++; $fark++
    "{0:D2} {1} o{2} {3}: SONUC YOK (log: {4}) · {5} sn" -f $no, $ad, $ornek, $dil, $log, $sn | Out-File $ozet -Append -Encoding utf8
  }
}
$env:OFIS_DIL = $eskiDil
"TOPLAM: $kosu koşu, $topK kontrol, $topB basarisiz, $fark sayı farkı" | Out-File $ozet -Append -Encoding utf8
Get-Content $ozet -Encoding utf8
