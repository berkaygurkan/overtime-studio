# v9c ölçüm düzeneği (YALNIZ gizli masaüstü "ofis_test": gerçek ekrana pencere çıkmaz, odak çalınmaz).
# Uygulamayı GERÇEK modda (OFIS_TEST yok; sahte APPDATA: kullanıcının ayarına yazılmaz) açar ve ölçer:
#   1) gözcünün (gorev_gizle.exe) Win32 değişiklik sayacı (SetWL / SetWindowPos / ShowWindow / DeleteTab) kararlı durumda, -Sure sn boyunca
#   2) masaüstündeki pencere olayları (SetWinEventHook: LOCATIONCHANGE, REORDER, SHOW/HIDE, FOREGROUND, STATECHANGE...) Overtime pencereleri için
#   3) z-sırası: başka bir pencere (V9C_FORM) öne alınınca Overtime üstte kalıyor mu (TOPMOST biti + sıra)
#   4) ardışık fare basma/bırakma iletileri V9C_FORM'a: olaylar bölünüyor mu (down/up/click, activated/deactivate sayıları)
# Kullanım: powershell -NoProfile -File tools\v9c_olcum.ps1 -Mod plaza|serit|bildirim -Ust 1|0 -Gozcu yok|eski|yeni [-Sure 60] [-Surum 9] [-EskiExe yol]
param([string]$Mod = "plaza", [int]$Ust = 1, [string]$Gozcu = "yeni", [int]$Sure = 60, [int]$Surum = 9, [string]$EskiExe = "")
$g = if ($env:OFIS_GODOT) { $env:OFIS_GODOT } else { "C:\Users\pc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" }
$proje = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\gizli_masaustu.ps1"
Add-Type -TypeDefinition @"
using System; using System.Threading; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class V9cBak {
  delegate bool EnumProc(IntPtr h, IntPtr l);
  public delegate void WinEvProc(IntPtr hook, uint ev, IntPtr hwnd, int idObj, int idChild, uint tid, uint time);
  [DllImport("user32.dll")] static extern IntPtr OpenDesktop(string n, int f, bool i, uint a);
  [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr d, EnumProc p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", EntryPoint="GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool SetThreadDesktop(IntPtr d);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr m, WinEvProc p, uint pid, uint tid, uint f);
  [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr h);
  [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
  [DllImport("user32.dll")] static extern bool PostThreadMessage(uint t, uint m, IntPtr w, IntPtr l);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
  public static List<string> Listele(HashSet<int> pidler) {
    var o = new List<string>();
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var th = new Thread(() => { SetThreadDesktop(d); int sira = 0;
      EnumDesktopWindows(d, (h, l) => {
        sira++; uint pid; GetWindowThreadProcessId(h, out pid);
        var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
        if (!(pidler.Contains((int)pid) || sb.ToString() == "V9C_FORM")) return true;
        long ex = GetWL(h, -20).ToInt64(); RECT r; GetWindowRect(h, out r);
        o.Add(String.Format("z#{0}|{1}|{2}|{3}x{4}@{5},{6}|{7}{8}{9}", sira, sb, IsWindowVisible(h) ? "gorunur" : "gizli", r.R - r.L, r.B - r.T, r.L, r.T,
          (ex & 0x8) != 0 ? "TOPMOST " : "", (ex & 0x80) != 0 ? "TOOLWINDOW " : "", (ex & 0x40000) != 0 ? "APPWINDOW" : ""));
        return true; }, IntPtr.Zero); });
    th.Start(); th.Join(); return o;
  }
  public static long FormBul() {
    long bulunan = 0; IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var th = new Thread(() => { SetThreadDesktop(d);
      EnumDesktopWindows(d, (h, l) => { var sb = new StringBuilder(64); GetWindowText(h, sb, 64); if (sb.ToString() == "V9C_FORM") bulunan = (long)h; return true; }, IntPtr.Zero); });
    th.Start(); th.Join(); return bulunan;
  }
  // ardışık basma/bırakma (bir "tıklama" = 2 ileti); form penceresine
  public static void Tikla(long hwnd, int adet) {
    IntPtr h = (IntPtr)hwnd; IntPtr lp = (IntPtr)((100 << 16) | 100); IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var th = new Thread(() => { SetThreadDesktop(d);
      for (int i = 0; i < adet; i++) { PostMessage(h, 0x201, (IntPtr)1, lp); Thread.Sleep(30); PostMessage(h, 0x202, IntPtr.Zero, lp); Thread.Sleep(70); } });
    th.Start(); th.Join();
  }
  // olay sayacı: hedef süreçlerin pencereleri için (yalnız pencere nesnesi, idObj==0)
  static Dictionary<string, int> sayac = new Dictionary<string, int>();
  static HashSet<int> hedef; static Thread kanca; static uint kancaTid; static WinEvProc cb;
  public static void KancaBaslat(HashSet<int> pidler) {
    hedef = pidler; sayac.Clear();
    IntPtr d = OpenDesktop("ofis_test", 0, false, 0x10000000u);
    var hazir = new ManualResetEvent(false);
    kanca = new Thread(() => {
      SetThreadDesktop(d); kancaTid = GetCurrentThreadId();
      cb = (hk, ev, h, io, ic, tid, t) => {
        if (io != 0) return;
        uint pid; GetWindowThreadProcessId(h, out pid); if (!hedef.Contains((int)pid)) return;
        var sb = new StringBuilder(64); GetWindowText(h, sb, 64);
        string k = "0x" + ev.ToString("X4") + " " + sb;
        lock (sayac) { int v; sayac.TryGetValue(k, out v); sayac[k] = v + 1; }
      };
      IntPtr hook = SetWinEventHook(0x0003, 0x800C, IntPtr.Zero, cb, 0, 0, 0);
      hazir.Set(); MSG m; while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { } UnhookWinEvent(hook); });
    kanca.IsBackground = true; kanca.Start(); hazir.WaitOne(3000);
  }
  public static void KancaSifirla() { lock (sayac) { sayac.Clear(); } }
  public static List<string> KancaOku() { var o = new List<string>(); lock (sayac) { foreach (var kv in sayac) o.Add(kv.Key + " = " + kv.Value); } o.Sort(); return o; }
  public static void KancaDurdur() { if (kanca != null) PostThreadMessage(kancaTid, 0x12, IntPtr.Zero, IntPtr.Zero); }
}
"@
function Agac($id) { $ids = @($id); foreach ($c in (Get-CimInstance Win32_Process -Filter "ParentProcessId=$id" -ErrorAction SilentlyContinue)) { $ids += Agac $c.ProcessId }; return $ids }
function Oku-Sayac($yol) { if (Test-Path $yol) { return (Get-Content $yol -Raw -ErrorAction SilentlyContinue) } else { return "(yok)" } }
function Sayi($s, $ad) { if ($s -match ("$ad=(\d+)")) { return [long]$Matches[1] } else { return -1 } }

# --- sahte APPDATA (kullanıcının gerçek ayar dosyasına dokunulmaz)
$ap = Join-Path $env:TEMP "ofis_appdata_v9c"
Remove-Item $ap -Recurse -Force -ErrorAction SilentlyContinue
$ud = "$ap\Godot\app_userdata\Overtime"
New-Item -ItemType Directory -Force $ud | Out-Null
$ayarYol = "$ud\ofis_ayarlar.json"
$ustMetin = if ($Ust -eq 1) { "true" } else { "false" }
"{`"mod`":`"$Mod`",`"surum`":$Surum,`"ust`":$ustMetin}" | Set-Content $ayarYol -Encoding UTF8
$env:APPDATA = $ap
Remove-Item Env:OFIS_TEST -ErrorAction SilentlyContinue
Remove-Item Env:OFIS_MOD -ErrorAction SilentlyContinue
$env:OFIS_ORNEK = "1"; $env:OFIS_PUANTAJ = "0"
$env:OFIS_PROBE_SURE = [string]($Sure + 30)
$gozLog = Join-Path $env:TEMP "v9c_gozcu_sayac.txt"; Remove-Item $gozLog -ErrorAction SilentlyContinue
$env:OFIS_GOZCU_LOG = $gozLog
Remove-Item Env:OFIS_GOZCU_EXE -ErrorAction SilentlyContinue
Remove-Item Env:OFIS_GOREV_GIZLE -ErrorAction SilentlyContinue
switch ($Gozcu) {
  "yok"  { $env:OFIS_GOREV_GIZLE = "0" }
  "eski" { if ($EskiExe -eq "") { throw "-EskiExe gerekli" }; $env:OFIS_GOZCU_EXE = $EskiExe }
  default { }
}
$log = Join-Path $env:TEMP "v9c_olcum.log"; Remove-Item $log -ErrorAction SilentlyContinue
$kok = Start-GizliMasaustu $g "--path `"$proje`" --script res://tools/probe_v9c.gd" $proje $log
Write-Output ("=== mod={0} ust={1} gozcu={2} surum_dosya={3} sure={4}s" -f $Mod, $Ust, $Gozcu, $Surum, $Sure)
$hwnd = 0; $godotPid = 0; $bas = Get-Date
while (((Get-Date) - $bas).TotalSeconds -lt 40 -and $hwnd -eq 0) {
  Start-Sleep -Milliseconds 300
  if (Test-Path $log) {
    $m = Select-String -Path $log -Pattern "^PID (\d+) HWND (\d+) (.*)" -Encoding UTF8
    if ($m) { $godotPid = [int]$m.Matches[0].Groups[1].Value; $hwnd = [long]$m.Matches[0].Groups[2].Value; Write-Output ("probe: " + $m.Matches[0].Value) }
  }
}
if ($hwnd -eq 0) {
  Write-Output "HATA: uygulama acilmadi"
  Get-Content $log -ErrorAction SilentlyContinue | Select-Object -First 20
  foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
  exit 1
}
$ayarMetin = (Get-Content $ayarYol -Raw).Trim()
Write-Output ("ayar dosyasi (acilistan sonra): " + $ayarMetin.Substring(0, [Math]::Min(120, $ayarMetin.Length)))
$set = New-Object 'System.Collections.Generic.HashSet[int]'
$formLog = Join-Path $env:TEMP "v9c_form.txt"; Remove-Item "$formLog*" -ErrorAction SilentlyContinue
$formKok = Start-GizliMasaustu "powershell.exe" "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\v9c_form.ps1`" -Log `"$formLog`"" $proje (Join-Path $env:TEMP "v9c_form_stdout.txt")
Start-Sleep -Seconds 5
$formHwnd = [V9cBak]::FormBul()
foreach ($i in (Agac $kok)) { [void]$set.Add([int]$i) }
if ($formHwnd -eq 0) { Write-Output "UYARI: V9C_FORM bulunamadi" }
Write-Output "-- z-sirasi A (form sonradan acildi; z#1 = en ust):"
foreach ($w in [V9cBak]::Listele($set)) { $p = $w -split "\|"; if ($p[2] -eq "gorunur") { Write-Output ("   {0} '{1}' {2} {3} [{4}]" -f $p[0], $p[1], $p[2], $p[3], $p[4]) } }
New-Item -ItemType File "$formLog.one" -Force | Out-Null
Start-Sleep -Seconds 2
Write-Output "-- z-sirasi B (V9C_FORM HWND_TOP ile one alindi):"
foreach ($w in [V9cBak]::Listele($set)) { $p = $w -split "\|"; if ($p[2] -eq "gorunur") { Write-Output ("   {0} '{1}' {2} {3} [{4}]" -f $p[0], $p[1], $p[2], $p[3], $p[4]) } }
# --- kararlı durum penceresi: sayaç + olay + tıklama
[V9cBak]::KancaBaslat($set)
Start-Sleep -Milliseconds 500
[V9cBak]::KancaSifirla()
$c0 = Oku-Sayac $gozLog
$f0 = Oku-Sayac $formLog
$t0 = Get-Date
$tik = 0
while (((Get-Date) - $t0).TotalSeconds -lt $Sure) {
  if ($formHwnd -ne 0) { [V9cBak]::Tikla($formHwnd, 1); $tik++ }
  Start-Sleep -Milliseconds 400
}
Start-Sleep -Milliseconds 800
$c1 = Oku-Sayac $gozLog
$f1 = Oku-Sayac $formLog
Write-Output ("-- gozcu sayaci basta : " + $c0.Trim())
Write-Output ("-- gozcu sayaci sonda : " + $c1.Trim())
foreach ($ad in @("setwl", "setpos", "show", "deltab")) { Write-Output ("   {0,-7} {1} sn'de degisim: {2}" -f $ad, $Sure, ((Sayi $c1 $ad) - (Sayi $c0 $ad))) }
Write-Output ("-- form olaylari basta: " + $f0.Trim())
Write-Output ("-- form olaylari sonda: " + $f1.Trim() + "   (gonderilen tiklama: $tik)")
Write-Output "-- pencere olaylari (Overtime surec agaci, $Sure sn; REORDER=0x8004 LOCATION=0x800B SHOW=0x8002 HIDE=0x8003 FOREGROUND=0x0003 STATE=0x800A):"
$ol = [V9cBak]::KancaOku()
if ($ol.Count -eq 0) { Write-Output "   (hic olay yok)" } else { foreach ($o in $ol) { Write-Output ("   " + $o) } }
[V9cBak]::KancaDurdur()
New-Item -ItemType File "$formLog.dur" -Force | Out-Null
Start-Sleep -Milliseconds 700
$ayarMetin = (Get-Content $ayarYol -Raw).Trim()
Write-Output ("ayar dosyasi (son): " + $ayarMetin.Substring(0, [Math]::Min(140, $ayarMetin.Length)))
foreach ($i in ((Agac $kok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
foreach ($i in ((Agac $formKok) | Sort-Object -Descending)) { Stop-Process -Id $i -Force -ErrorAction SilentlyContinue }
Get-Content $log -Encoding UTF8 | Select-String "ERROR|SCRIPT|Parse" | Select-Object -First 5
