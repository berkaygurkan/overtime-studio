# Eski -> yeni test betigi adlari (v10.5 D5). kilitli_calistir.ps1 ve calistir_v3.ps1 dot-source eder.
$script:EskiTestAdlari = @{
  "ekran_goruntusu_v9d" = "ekran_plaza_gorunum"
  "ekran_goruntusu_v95a" = "ekran_plaza_cila"
  "ekran_goruntusu_v101a" = "ekran_plaza_direktor"
  "ekran_goruntusu_v104b" = "ekran_plaza_saglik"
  "ekran_goruntusu_v101b" = "ekran_ofis_direktor"
  "ekran_goruntusu_v102c" = "ekran_ofis_zincir"
  "ekran_goruntusu_v96b" = "ekran_ofis_duzenle"
  "ekran_goruntusu_v95b" = "ekran_detay_metin"
  "ekran_goruntusu_v102a" = "ekran_detay_rol"
  "ekran_goruntusu_v102b" = "ekran_detay_zincir"
  "ekran_goruntusu_v94" = "ekran_detay_cevap"
  "ekran_goruntusu_v95c" = "ekran_serit_cila"
  "ekran_goruntusu_v7" = "ekran_serit_gezinme"
  "ekran_goruntusu_v8" = "ekran_pano_puantaj"
  "ekran_goruntusu_v103a" = "ekran_pano_token"
  "ekran_goruntusu_v8b" = "ekran_bildirim_olay"
  "ekran_goruntusu_v962" = "ekran_bildirim_tikla"
  "ekran_goruntusu_v96a" = "ekran_menu_duzenle"
  "ekran_goruntusu_v6" = "ekran_menu_dugme"
  "ekran_goruntusu_v104a" = "ekran_menu_hook"
}
function Cevir-EskiBetikAdi([string]$Betik) {
  $ad = [System.IO.Path]::GetFileNameWithoutExtension($Betik)
  if ($script:EskiTestAdlari.ContainsKey($ad)) {
    $yol = Join-Path (Split-Path -Parent $PSScriptRoot) ("tools\" + $ad + ".gd")
    if (-not (Test-Path $yol)) {
      $yeni = $script:EskiTestAdlari[$ad]
      Write-Host "UYARI: eski ad, yeni: res://tools/$yeni.gd"
      return ($Betik -replace [regex]::Escape($ad), $yeni)
    }
  }
  return $Betik
}
