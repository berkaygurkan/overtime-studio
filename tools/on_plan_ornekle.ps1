# QA_KONTROL_LISTESI A1: koşu sırasında GERÇEK masaüstünün ön plan penceresini 100 ms'de bir örnekler (YALNIZ OKUR, hiçbir şeye dokunmaz).
# Test süreç ağacının (kök PID verilirse) penceresi ön plana geçerse sayar; ön plan değişimlerini sayar.
# Kullanım: powershell -NoProfile -File tools\on_plan_ornekle.ps1 -Saniye 240 [-KokPid 1234]
param([int]$Saniye = 240, [int]$KokPid = 0, [string]$Cikti = "")
Add-Type -TypeDefinition @"
using System; using System.Text; using System.Runtime.InteropServices;
public static class OnPlan {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
}
"@
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
$son = [IntPtr]::Zero; $degisim = 0; $biz = 0; $ornek = 0; $ad = @{}
$bitis = (Get-Date).AddSeconds($Saniye)
while ((Get-Date) -lt $bitis) {
  $h = [OnPlan]::GetForegroundWindow(); $ornek++
  [uint32]$p = 0; [void][OnPlan]::GetWindowThreadProcessId($h, [ref]$p)
  if ($h -ne $son) { $degisim++; $son = $h }
  if (-not $ad.ContainsKey([int]$p)) { $ad[[int]$p] = (Get-Process -Id $p -ErrorAction SilentlyContinue).ProcessName }
  if ($ad[[int]$p] -match "Godot|Overtime") { $biz++ }

  Start-Sleep -Milliseconds 100
}
$sonuc = "ON PLAN ORNEKLEME: $ornek ornek / $Saniye sn · ön plan değişimi: $degisim (kullanıcının kendi eylemleri dahil) · Godot/Overtime işlemi ön planda: $biz ornek · görülen farklı PID sayısı: $($ad.Count)"
if ($Cikti -ne "") { $sonuc | Out-File -Encoding utf8 $Cikti }
$sonuc
