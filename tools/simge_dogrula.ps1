# Gizli masaüstünde Overtime penceresinin simgesini doğrular (Godot varsayılan simgesi DEĞİL, marka simgesi mi).
# WM_GETICON (BIG/SMALL) ile pencerenin HICON'unu okur, GetDIBits ile pikselleri alır: lacivert (#1E2440) oranı + yanık sarı (#FFC94A) oranı.
# Kullanım: powershell -NoProfile -File tools\simge_dogrula.ps1 [-Bekle 5]       (yalnız KENDİ süreç ağacını kapatır; gerçek ekrana pencere çıkmaz)
param([int]$Bekle = 5, [string]$Exe = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\test_kopyasi.ps1"
. "$PSScriptRoot\gizli_masaustu.ps1"
Add-Type -TypeDefinition @"
using System; using System.Threading; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class SimgeBak {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr OpenDesktop(string n, int f, bool i, uint a);
  [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr d, EnumProc p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool SetThreadDesktop(IntPtr d);
  [DllImport("user32.dll", SetLastError=true)] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
  [DllImport("user32.dll", EntryPoint="GetClassLongPtrW")] static extern IntPtr GetClassLongPtr(IntPtr h, int i);
  [DllImport("user32.dll")] static extern bool GetIconInfo(IntPtr hIcon, out ICONINFO ii);
  [DllImport("gdi32.dll")] static extern int GetObject(IntPtr h, int n, out BITMAP b);
  [DllImport("gdi32.dll")] static extern int GetDIBits(IntPtr hdc, IntPtr hbm, uint start, uint lines, byte[] bits, ref BITMAPINFO bi, uint usage);
  [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
  [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
  [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] public struct ICONINFO { public bool fIcon; public int xH, yH; public IntPtr mask, color; }
  [StructLayout(LayoutKind.Sequential)] public struct BITMAP { public int type, w, h, wb; public short planes, bpp; public IntPtr bits; }
  [StructLayout(LayoutKind.Sequential)] public struct BITMAPINFOHEADER { public uint size; public int w, h; public ushort planes, bpp; public uint comp, sizeImg; public int xpm, ypm; public uint used, imp; }
  [StructLayout(LayoutKind.Sequential)] public struct BITMAPINFO { public BITMAPINFOHEADER h; public uint c0; }
  static string Analiz(IntPtr hicon, string ad) {
    if (hicon == IntPtr.Zero) return ad + ": simge yok (0)";
    ICONINFO ii; if (!GetIconInfo(hicon, out ii)) return ad + ": GetIconInfo basarisiz";
    BITMAP bm; GetObject(ii.color, Marshal.SizeOf(typeof(BITMAP)), out bm);
    var bi = new BITMAPINFO(); bi.h.size = (uint)Marshal.SizeOf(typeof(BITMAPINFOHEADER)); bi.h.w = bm.w; bi.h.h = -bm.h; bi.h.planes = 1; bi.h.bpp = 32;
    var px = new byte[bm.w * bm.h * 4]; IntPtr dc = GetDC(IntPtr.Zero);
    GetDIBits(dc, ii.color, 0, (uint)bm.h, px, ref bi, 0); ReleaseDC(IntPtr.Zero, dc);
    int navy = 0, sari = 0, say = 0; long r = 0, g = 0, b = 0;
    for (int i = 0; i < px.Length; i += 4) {
      int B = px[i], G = px[i+1], R = px[i+2], A = px[i+3];
      bool opak = A > 128 || (A == 0 && (R + G + B) > 0);
      if (!opak) continue; say++; r += R; g += G; b += B;
      if (Math.Abs(R - 30) + Math.Abs(G - 36) + Math.Abs(B - 64) < 60) navy++;
      if (Math.Abs(R - 255) + Math.Abs(G - 201) + Math.Abs(B - 74) < 80) sari++;
    }
    DeleteObject(ii.color); DeleteObject(ii.mask);
    if (say == 0) return ad + ": " + bm.w + "x" + bm.h + " piksel okunamadi";
    return String.Format("{0}: {1}x{2} ort_renk=({3},{4},{5}) lacivert=%{6} yanik_sari=%{7} -> {8}", ad, bm.w, bm.h, r/say, g/say, b/say, 100*navy/say, 100*sari/say,
      (100*navy/say >= 25 && 100*sari/say >= 1) ? "MARKA SIMGESI" : "MARKA SIMGESI DEGIL");
  }
  public static List<string> Listele(HashSet<int> pidler) {
    var o = new List<string>();
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    if (d == IntPtr.Zero) { o.Add("masaustu acilamadi"); return o; }
    var th = new Thread(() => { SetThreadDesktop(d);
    EnumDesktopWindows(d, (h, l) => {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (!pidler.Contains((int)pid)) return true;
      var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
      IntPtr big, small; SendMessageTimeout(h, 0x7F, (IntPtr)1, IntPtr.Zero, 2, 500, out big); SendMessageTimeout(h, 0x7F, IntPtr.Zero, IntPtr.Zero, 2, 500, out small);
      IntPtr cls = GetClassLongPtr(h, -14); IntPtr clsSm = GetClassLongPtr(h, -34);
      o.Add("PENCERE '" + sb + "' pid=" + pid);
      o.Add("  " + Analiz(big, "WM_GETICON BIG"));
      o.Add("  " + Analiz(small, "WM_GETICON SMALL"));
      o.Add("  " + Analiz(cls, "GCLP_HICON"));
      o.Add("  " + Analiz(clsSm, "GCLP_HICONSM"));
      return true;
    }, IntPtr.Zero); });
    th.Start(); th.Join();
    return o;
  }
}
"@
$env:OFIS_TEST = "1"; $env:OFIS_ORNEK = "1"
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
$kopya = Hazirla-TestKopyasi
$log = Join-Path $kopya "shots\simge.log"
if ($Exe -ne "") { $kok = Start-GizliMasaustu $Exe "" (Split-Path -Parent $Exe) $log } else { $kok = Start-GizliMasaustu $g "--path `"$kopya`"" $kopya $log }
Start-Sleep -Seconds $Bekle
$set = New-Object 'System.Collections.Generic.HashSet[int]'
foreach ($i in (Agac $kok)) { [void]$set.Add([int]$i) }
[SimgeBak]::Listele($set) | ForEach-Object { $_ }
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
