# v9c ölçüm yardımcısı: gizli masaüstünde sıradan bir pencere ("başka uygulama" yerine geçer). Olayları sayar, dosyaya yazar.
# Argüman: log dosyası. "<log>.one" dosyası belirince pencereyi z-sırasında en öne (HWND_TOP) alır; "<log>.dur" belirince ya da 240 sn sonra çıkar.
param([string]$Log)
Add-Type -AssemblyName System.Windows.Forms
$script:s = @{ down = 0; up = 0; click = 0; activated = 0; deactivate = 0 }
$f = New-Object System.Windows.Forms.Form
$f.Text = "V9C_FORM"; $f.StartPosition = "Manual"; $f.Location = New-Object System.Drawing.Point(60, 60); $f.Size = New-Object System.Drawing.Size(420, 300)
$f.add_MouseDown({ $script:s.down++ }); $f.add_MouseUp({ $script:s.up++ }); $f.add_Click({ $script:s.click++ })
$f.add_Activated({ $script:s.activated++ }); $f.add_Deactivate({ $script:s.deactivate++ })
$t = New-Object System.Windows.Forms.Timer; $t.Interval = 500
$bas = Get-Date
$t.add_Tick({
  Set-Content -Path $Log -Value ("down={0} up={1} click={2} activated={3} deactivate={4}" -f $script:s.down, $script:s.up, $script:s.click, $script:s.activated, $script:s.deactivate)
  if (Test-Path "$Log.one") { Remove-Item "$Log.one" -ErrorAction SilentlyContinue; $f.BringToFront() }
  if ((Test-Path "$Log.dur") -or ((Get-Date) - $bas).TotalSeconds -gt 240) { $f.Close() }
})
$t.Start()
$f.ShowDialog() | Out-Null
