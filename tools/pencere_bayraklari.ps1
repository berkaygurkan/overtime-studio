# Gizli masaüstünde bir Godot betiğini çalıştırır, ortasında o masaüstündeki pencerelerin Win32 stilini yazar.
# Kullanım: powershell -NoProfile -File tools\pencere_bayraklari.ps1 [-Betik res://tools/probe_pencere.gd] [-Bekle 4] [-Ortam "OFIS_TEST=1;OFIS_ORNEK=1"]
param([string]$Betik = "res://tools/probe_pencere.gd", [int]$Bekle = 4, [string]$Ortam = "OFIS_TEST=1;OFIS_ORNEK=1", [string]$Exe = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\gizli_masaustu.ps1"
Add-Type -TypeDefinition @"
using System; using System.Threading; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class PencereBak {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr OpenDesktop(string n, int f, bool i, uint a);
  [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr d, EnumProc p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", EntryPoint="GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr h, uint c);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool SetThreadDesktop(IntPtr d);
  [DllImport("user32.dll", SetLastError=true)] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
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
      long ex = GetWL(h, -20).ToInt64(); long st = GetWL(h, -16).ToInt64();
      RECT r; GetWindowRect(h, out r);
      IntPtr hr = IntPtr.Zero; int cx = (r.L + r.R) / 2, cy = (r.T + r.B) / 2; IntPtr lp = (IntPtr)(((cy & 0xFFFF) << 16) | (cx & 0xFFFF));
      bool ok = SendMessageTimeout(h, 0x84, IntPtr.Zero, lp, 2, 500, out hr) != IntPtr.Zero; long hit = ok ? hr.ToInt64() : -99;
      IntPtr hr2 = IntPtr.Zero; IntPtr lp2 = (IntPtr)((((r.T + 14) & 0xFFFF) << 16) | ((r.L + 10) & 0xFFFF));
      bool ok2 = SendMessageTimeout(h, 0x84, IntPtr.Zero, lp2, 2, 500, out hr2) != IntPtr.Zero; long hit2 = ok2 ? hr2.ToInt64() : -99;
      IntPtr owner = GetWindow(h, 4);
      o.Add(String.Format("'{0}' vis={1} sahip={2} rect=({3},{4},{5}x{6}) EX[{7}{8}{9}{10}{11}{12}] WS[{13}{14}] hit_orta={15} hit_sol10_14={16}",
        sb, IsWindowVisible(h), owner != IntPtr.Zero, r.L, r.T, r.R - r.L, r.B - r.T,
        (ex & 0x40000) != 0 ? "APPWINDOW " : "", (ex & 0x80) != 0 ? "TOOLWINDOW " : "", (ex & 0x8000000) != 0 ? "NOACTIVATE " : "",
        (ex & 0x8) != 0 ? "TOPMOST " : "", (ex & 0x20) != 0 ? "TRANSPARENT " : "", (ex & 0x80000) != 0 ? "LAYERED " : "",
        (st & 0x80000000L) != 0 ? "POPUP " : "", (st & 0xC00000L) == 0xC00000L ? "CAPTION" : "", hit == -1 ? "GECIRGEN(-1)" : hit.ToString(), hit2 == -1 ? "GECIRGEN(-1)" : hit2.ToString()));
      return true;
    }, IntPtr.Zero); });
    th.Start(); th.Join();
    return o;
  }
}
"@
foreach ($kv in ($Ortam -split ";")) { if ($kv -match "^(.+?)=(.*)$") { Set-Item -Path "Env:$($Matches[1])" -Value $Matches[2] } }
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
$log = Join-Path $env:TEMP "pencere_bayraklari.log"
if ($Exe -ne "") { $kok = Start-GizliMasaustu $Exe "" $proje $log } else { $kok = Start-GizliMasaustu $g "--path `"$proje`" --script $Betik" $proje $log }
Start-Sleep -Seconds $Bekle
$set = New-Object 'System.Collections.Generic.HashSet[int]'
foreach ($i in (Agac $kok)) { [void]$set.Add([int]$i) }
[PencereBak]::Listele($set) | ForEach-Object { $_ }
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
