# v10.4 E6: hook komutunun gecikmesi. Gerçek komut metnini scripts/hook_kopru.gd'den okur, geçici LOCALAPPDATA ile çalıştırır,
# örnek PermissionRequest JSON'unu stdin'e verir, <guid>.json dosyasının oluşma süresini (ms) ölçer. Gerçek %LOCALAPPDATA%'ya ve settings.json'a dokunmaz.
# Kullanım: powershell -NoProfile -File tools\hook_gecikme.ps1 [-Tekrar 10]
param([int]$Tekrar = 10)
$kaynak = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '..\scripts\hook_kopru.gd')
$m = [regex]::Match($kaynak, 'const KOMUT := "(.*)"\r?\n')
if (-not $m.Success) { Write-Output 'KOMUT bulunamadi'; exit 2 }
$komut = $m.Groups[1].Value.Replace('\', '\')
$json = '{"session_id":"sid-gecikme-test","hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"npm test","description":"Testleri calistir"},"cwd":"C:/x/proje"}'
$gecici = Join-Path $env:TEMP ("overtime_hook_gecikme_" + [guid]::NewGuid().ToString('N'))
$hook = Join-Path $gecici 'Overtime\hook'
New-Item -ItemType Directory -Force $hook | Out-Null
$sure = @()
try {
  for ($i = 0; $i -lt $Tekrar; $i++) {
    Get-ChildItem $hook -File -ErrorAction SilentlyContinue | Remove-Item -Force
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell.exe'
    $psi.Arguments = '-NoProfile -NonInteractive -Command "' + $komut.Replace('"', '\"') + '"'
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $true
    $psi.EnvironmentVariables['LOCALAPPDATA'] = $gecici
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = [Diagnostics.Process]::Start($psi)
    $p.StandardInput.Write($json)
    $p.StandardInput.Close()
    while ((Get-ChildItem $hook -File -Filter *.json -ErrorAction SilentlyContinue | Measure-Object).Count -eq 0 -and $sw.ElapsedMilliseconds -lt 10000) { Start-Sleep -Milliseconds 1 }
    $ms = $sw.ElapsedMilliseconds
    $p.WaitForExit()
    $cikti = $p.StandardOutput.ReadToEnd()
    $dosya = Get-ChildItem $hook -File -Filter *.json | Select-Object -First 1
    $icerik = if ($dosya) { Get-Content -Raw -Encoding UTF8 $dosya.FullName } else { '' }
    $dogru = ($icerik -eq $json) -and ($cikti -eq '')
    $sure += $ms
    Write-Output ("tekrar {0}: {1} ms, icerik dogru+stdout bos: {2}" -f ($i + 1), $ms, $dogru)
  }
} finally {
  Remove-Item -Recurse -Force $gecici -ErrorAction SilentlyContinue
}
$ort = ($sure | Measure-Object -Average).Average
$mak = ($sure | Measure-Object -Maximum).Maximum
Write-Output ("GECIKME: ortalama {0:N0} ms, maks {1} ms ({2} tekrar)" -f $ort, $mak, $sure.Count)
