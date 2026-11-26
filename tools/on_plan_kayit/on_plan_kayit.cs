// v9.6.2 teşhis: GERÇEK masaüstünde ön plan kaydı. YALNIZ OKUR: hiçbir pencereye yazmaz, odak/konum/stil değiştirmez,
// tuş/fare göndermez, pencere açmaz (konsolsuz winexe). Sadece GetForegroundWindow / WindowFromPoint / GetAsyncKeyState okur.
// Kullanım: on_plan_kayit.exe <cikti.txt> <saniye>
// Kaydeder: (1) ön plan değişimleri (süreç, başlık, sınıf), (2) her sol/sağ tıklamada imlecin altındaki pencere + kök pencere,
//           (3) her 2 sn'de Overtime süreç ağacının görünür pencereleri (konum, EXSTYLE: TOPMOST/NOACTIVATE/TRANSPARENT/LAYERED/TOOLWINDOW).
// Derleme: csc /target:winexe /out:on_plan_kayit.exe on_plan_kayit.cs
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static class Kayit
{
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint b, out uint v, uint f);

    static StreamWriter yaz;
    static Stopwatch sw = Stopwatch.StartNew();
    static Dictionary<uint, string> adlar = new Dictionary<uint, string>();

    static string Ad(uint pid)
    {
        string a; if (adlar.TryGetValue(pid, out a)) return a;
        try { a = Process.GetProcessById((int)pid).ProcessName; } catch { a = "?"; }
        adlar[pid] = a; return a;
    }
    static string Tanim(IntPtr h)
    {
        if (h == IntPtr.Zero) return "(yok)";
        uint pid; GetWindowThreadProcessId(h, out pid);
        var t = new StringBuilder(160); GetWindowText(h, t, 160);
        var c = new StringBuilder(96); GetClassName(h, c, 96);
        long ex = GetWL(h, -20).ToInt64();
        RECT r; GetWindowRect(h, out r);
        return string.Format("{0}[{1}] \"{2}\" sinif={3} {4} rect={5},{6},{7},{8}", Ad(pid), pid, t, c, Bayrak(ex), r.L, r.T, r.R, r.B);
    }
    static string Bayrak(long ex)
    {
        var s = new List<string>();
        if ((ex & 0x8L) != 0) s.Add("TOPMOST");
        if ((ex & 0x8000000L) != 0) s.Add("NOACTIVATE");
        if ((ex & 0x20L) != 0) s.Add("TRANSPARENT");
        if ((ex & 0x80000L) != 0) s.Add("LAYERED");
        if ((ex & 0x80L) != 0) s.Add("TOOLWINDOW");
        if ((ex & 0x40000L) != 0) s.Add("APPWINDOW");
        return "[" + string.Join("|", s) + "]";
    }
    static void Satir(string m) { yaz.WriteLine(string.Format("{0,8:F2} {1}", sw.Elapsed.TotalSeconds, m)); yaz.Flush(); }

    static void OvertimePencereleri()
    {
        EnumWindows((h, l) =>
        {
            if (!IsWindowVisible(h)) return true;
            uint pid; GetWindowThreadProcessId(h, out pid);
            string a = Ad(pid);
            if (a.StartsWith("Overtime") || a == "Ofis") Satir("  OT " + Tanim(h));
            return true;
        }, IntPtr.Zero);
    }

    static void Main(string[] a)
    {
        string yol = a.Length > 0 ? a[0] : "on_plan_kayit.txt";
        int sure = a.Length > 1 ? int.Parse(a[1]) : 180;
        yaz = new StreamWriter(yol, false, new UTF8Encoding(false));
        uint kilit; SystemParametersInfo(0x2000, 0, out kilit, 0);   // SPI_GETFOREGROUNDLOCKTIMEOUT
        Satir("BASLA sure=" + sure + " sn, ForegroundLockTimeout=" + kilit + " ms");
        IntPtr onceki = IntPtr.Zero; bool solB = false, sagB = false; long sonListe = -10000;
        while (sw.Elapsed.TotalSeconds < sure)
        {
            IntPtr f = GetForegroundWindow();
            if (f != onceki) { Satir("ON_PLAN " + Tanim(f)); onceki = f; }
            bool sol = (GetAsyncKeyState(0x01) & 0x8000) != 0, sag = (GetAsyncKeyState(0x02) & 0x8000) != 0;
            if ((sol && !solB) || (sag && !sagB))
            {
                POINT p; GetCursorPos(out p);
                IntPtr w = WindowFromPoint(p);
                Satir(string.Format("TIK {0} @{1},{2} alt={3}", sol ? "sol" : "sag", p.X, p.Y, Tanim(w)));
                IntPtr k = GetAncestor(w, 2);
                if (k != w) Satir("    kok=" + Tanim(k));
            }
            solB = sol; sagB = sag;
            if (sw.ElapsedMilliseconds - sonListe >= 2000) { sonListe = sw.ElapsedMilliseconds; Satir("OVERTIME_PENCERELERI"); OvertimePencereleri(); }
            Thread.Sleep(20);
        }
        Satir("BITTI");
        yaz.Close();
    }
}
