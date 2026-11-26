# Görev çubuğu / alt-tab gizleme gözcüsü (gorev_gizle.exe) testi. YALNIZ gizli masaüstünde (tools/gizli_masaustu.ps1).
# probe_gorev.gd fazları çalıştırır; her fazdan 2 sn sonra ana pencere ve diğer pencerelerin Win32 EXSTYLE'ı örneklenir.
# Çıktı: faz başına pencere stilleri, gözcü RAM/CPU, gerçek tıklama/klavye sonucu, ana süreç ölünce gözcünün çıkışı.
# Kullanım: powershell -NoProfile -File tools\gorev_gizle_test.ps1 [-Gercek 0|1]
#   -Gercek 0: OFIS_TEST=1 (test modu)    -Gercek 1: gerçek mod (hap/şerit gerçekten hep üstte), SAHTE APPDATA ile (kullanıcının ayarlarına yazılmaz)
param([int]$Gercek = 0, [int]$Zaman = 110)
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\gizli_masaustu.ps1"
Add-Type -TypeDefinition @"
using System; using System.Threading; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class GorevBak {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr OpenDesktop(string n, int f, bool i, uint a);
  [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr d, EnumProc p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", EntryPoint="GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool SetThreadDesktop(IntPtr d);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public static List<string> Listele(HashSet<int> pidler) {
    var o = new List<string>();
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    if (d == IntPtr.Zero) { o.Add("masaustu acilamadi"); return o; }
    var th = new Thread(() => { SetThreadDesktop(d);
      EnumDesktopWindows(d, (h, l) => {
        uint pid; GetWindowThreadProcessId(h, out pid);
        if (!pidler.Contains((int)pid)) return true;
        var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
        long ex = GetWL(h, -20).ToInt64(); RECT r; GetWindowRect(h, out r);
        o.Add(String.Format("{0}|{1}|{2}|{3}x{4}|{5}{6}{7}{8}", (long)h, sb, IsWindowVisible(h), r.R - r.L, r.B - r.T,
          (ex & 0x40000) != 0 ? "APPWINDOW " : "", (ex & 0x80) != 0 ? "TOOLWINDOW " : "", (ex & 0x8) != 0 ? "TOPMOST " : "", (ex & 0x8000000) != 0 ? "NOACTIVATE" : ""));
        return true;
      }, IntPtr.Zero); });
    th.Start(); th.Join(); return o;
  }
  // gerçek iletiler (ana pencere HWND'sine): fare + klavye
  public static void Tikla(long hwnd, int x, int y) {
    IntPtr lp = (IntPtr)(((y & 0xFFFF) << 16) | (x & 0xFFFF)); IntPtr h = (IntPtr)hwnd;
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var th = new Thread(() => { SetThreadDesktop(d);
      PostMessage(h, 0x200, IntPtr.Zero, lp); Thread.Sleep(150);
      PostMessage(h, 0x201, (IntPtr)1, lp); Thread.Sleep(90);
      PostMessage(h, 0x202, IntPtr.Zero, lp); });
    th.Start(); th.Join();
  }
  public static void Tus(long hwnd, int vk) {
    IntPtr h = (IntPtr)hwnd;
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var th = new Thread(() => { SetThreadDesktop(d);
      PostMessage(h, 0x100, (IntPtr)vk, (IntPtr)0x00010001); Thread.Sleep(80);
      PostMessage(h, 0x101, (IntPtr)vk, (IntPtr)unchecked((int)0xC0010001)); });
    th.Start(); th.Join();
  }
}
"@
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
Remove-Item Env:OFIS_MOD -ErrorAction SilentlyContinue
$env:OFIS_ORNEK = "1"
$env:OFIS_PUANTAJ = "0"
if ($Gercek -eq 0) { $env:OFIS_TEST = "1" } else {
  Remove-Item Env:OFIS_TEST -ErrorAction SilentlyContinue
  $ap = Join-Path $env:TEMP "ofis_appdata_gorev"
  New-Item -ItemType Directory -Force "$ap\Godot\app_userdata\Overtime" | Out-Null
  '{"mod":"bildirim","surum":8,"ust":true}' | Set-Content "$ap\Godot\app_userdata\Overtime\ofis_ayarlar.json" -Encoding UTF8
  $env:APPDATA = $ap
}
$log = Join-Path $env:TEMP ("gorev_gizle_test_{0}.log" -f $Gercek)
Remove-Item $log -ErrorAction SilentlyContinue
$kok = Start-GizliMasaustu $g "--path `"$proje`" --script res://tools/probe_gorev.gd" $proje $log
Write-Output "kok PID $kok, gercek=$Gercek"
$hwnd = 0; $gorulen = 0; $son = $false; $bas = Get-Date; $godotPid = 0
$cpuIlk = $null; $cpuIlkT = $null
while (((Get-Date) - $bas).TotalSeconds -lt $Zaman -and -not $son) {
  Start-Sleep -Milliseconds 400
  if (-not (Test-Path $log)) { continue }
  $satirlar = @(Get-Content $log -Encoding UTF8 -ErrorAction SilentlyContinue)
  while ($gorulen -lt $satirlar.Count) {
    $s = $satirlar[$gorulen]; $gorulen++
    if ($s -match "^PID (\d+) HWND (\d+)") { $godotPid = [int]$Matches[1]; $hwnd = [long]$Matches[2]; Write-Output $s }
    elseif ($s -match "^DURUM") { Write-Output "  $s" }
    elseif ($s -match "^TIKLA (\d+) (\d+)") { [GorevBak]::Tikla($hwnd, [int]$Matches[1], [int]$Matches[2]); Write-Output "  -> gercek fare tiklamasi gonderildi ($($Matches[1]),$($Matches[2]))" }
    elseif ($s -match "^TUS") { [GorevBak]::Tus($hwnd, 0x1B); Write-Output "  -> gercek klavye Esc gonderildi" }
    elseif ($s -match "^FAZ (\d+) (.*)") {
      Write-Output $s
      if ($Matches[1] -eq "11") { $son = $true; break }
      Start-Sleep -Seconds 2
      $set = New-Object 'System.Collections.Generic.HashSet[int]'
      foreach ($i in (Agac $kok)) { [void]$set.Add([int]$i) }
      foreach ($w in ([GorevBak]::Listele($set) | Sort-Object)) { $p = $w -split "\|"; if ($p[2] -eq "True" -or $p[1] -eq "Overtime") { Write-Output ("    '{0}' gorunur={1} {2} EX: {3}" -f $p[1], $p[2], $p[3], $p[4]) } }
      $goz = @(Get-Process -Name gorev_gizle -ErrorAction SilentlyContinue | Where-Object { $set.Contains($_.Id) })
      foreach ($z in $goz) { Write-Output ("    gozcu PID {0} RAM {1:N1} MB (ozel {2:N1} MB) CPU toplam {3:N3} sn" -f $z.Id, ($z.WorkingSet64 / 1MB), ($z.PrivateMemorySize64 / 1MB), $z.TotalProcessorTime.TotalSeconds) }
      if ($goz.Count -eq 0) { Write-Output "    gozcu YOK" }
      elseif ($goz.Count -eq 1) {
        if ($null -eq $cpuIlk) { $cpuIlk = $goz[0].TotalProcessorTime.TotalSeconds; $cpuIlkT = Get-Date; $cpuPid = $goz[0].Id }
        if ($cpuPid -eq $goz[0].Id) { $cpuSon = $goz[0].TotalProcessorTime.TotalSeconds; $cpuSonT = Get-Date; $ramSon = $goz[0].WorkingSet64 / 1MB }
      }
    }
  }
}
# gözcü CPU yüzdesi (ilk örnekten şimdiye)
if ($null -ne $cpuIlk -and $null -ne $cpuSonT) {
  $dt = ($cpuSonT - $cpuIlkT).TotalSeconds
  $dc = $cpuSon - $cpuIlk
  Write-Output ("GOZCU CPU: {0:N3} sn / {1:N0} sn = %{2:N3} tek cekirdek; RAM {3:N1} MB (ayni gozcu sureci, ilk ve son faz ornegi)" -f $dc, $dt, (100.0 * $dc / [math]::Max($dt, 1)), $ramSon)
}
$goz = @(Get-Process -Name gorev_gizle -ErrorAction SilentlyContinue | Where-Object { (Agac $kok) -contains $_.Id })
# ana süreç ölünce gözcü çıkıyor mu (yalnız kendi ağacımdaki Godot süreci öldürülür)
if ($goz.Count -ge 1 -and $godotPid -gt 0 -and ((Agac $kok) -contains $godotPid)) {
  $gp = $goz[0].Id
  Stop-Process -Id $godotPid -Force -ErrorAction SilentlyContinue
  $t0 = Get-Date; $cikti = $false
  while (((Get-Date) - $t0).TotalSeconds -lt 5) { if (-not (Get-Process -Id $gp -ErrorAction SilentlyContinue)) { $cikti = $true; break }; Start-Sleep -Milliseconds 100 }
  Write-Output ("ANA SUREC OLDU (PID {0}) -> gozcu {1} {2}" -f $godotPid, $gp, $(if ($cikti) { ("{0:N1} sn icinde CIKTI" -f ((Get-Date) - $t0).TotalSeconds) } else { "HALA CALISIYOR" }))
}
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
Write-Output "--- log (hatalar)"
Get-Content $log -Encoding UTF8 | Select-String "ERROR|SCRIPT|Parent node" | Select-Object -First 10
