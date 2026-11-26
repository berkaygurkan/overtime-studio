// Overtime tam ekran gozcusu (v10a oyun/film profili; v9.6.1 kilitlenme duzeltmesi).
// Kullanim: tam_ekran.exe <durum dosyasi> <ana PID>      |  tam_ekran.exe --oz-test   (karar mantigi oz testi, pencere yok)
// YALNIZ OKUR: hicbir pencereye yazmaz (stil/konum/odak yok), klavye/fare yok, DLL enjeksiyonu yok (WINEVENT_OUTOFCONTEXT).
// Dosyaya "<durum> <oturum>" yazar: durum 1 = tam ekran uygulama (oyun/film) on planda ya da az once oradaydi, 0 = degil.
//   oturum: oyun penceresi her yeniden on plana geldiginde artar (uygulama, kullanici modu elle degistirdiyse profili yeniden devreye sokar).
// v9.6.1 KILITLENME: gercek tam ekran (DXGI) oyunlar, ustte TOPMOST pencere varken tam ekrana donemeyip kucuk kalabiliyor; eski surum
//   oyunun ekrani kaplamasini bekliyordu -> ikisi birbirini bekliyordu. Simdi:
//   - Bir kez tam ekran gorulen pencere "bilinen oyun" olur; o pencere ON PLANA GELDIGI AN (kaplamasini beklemeden) durum 1.
//   - Olay kancasi (EVENT_SYSTEM_FOREGROUND / MINIMIZEEND) ile aninda; ayrica 500 ms yoklama.
//   - 0'a donus: on planda bilinen oyun yok ve tam ekran yok, 8 sn KESINTISIZ (hizli alt-tab'da plaza gelip gitmez);
//     bilinen oyunlarin hepsi kapandiysa 1 sn.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text;
using System.Runtime.InteropServices;

static class TamEkran
{
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int state);
    delegate void WinEvProc(IntPtr hook, uint ev, IntPtr hwnd, int idObj, int idChild, uint tid, uint time);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr m, WinEvProc p, uint pid, uint tid, uint f);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr h);
    [DllImport("user32.dll")] static extern bool PeekMessage(out MSG m, IntPtr h, uint a, uint b, uint remove);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);
    [DllImport("user32.dll")] static extern uint MsgWaitForMultipleObjects(uint n, IntPtr[] handles, bool all, uint ms, uint mask);

    const int QUNS_RUNNING_D3D_FULL_SCREEN = 3, QUNS_PRESENTATION_MODE = 4;
    const uint EVENT_SYSTEM_FOREGROUND = 0x0003, EVENT_SYSTEM_MINIMIZEEND = 0x0017;
    const uint WINEVENT_OUTOFCONTEXT = 0x0000, WINEVENT_SKIPOWNPROCESS = 0x0002;
    public const double CIKIS_SN = 8.0;        // on plan oyundan bu kadar kesintisiz uzak kalinca 0
    public const double KAPANDI_SN = 1.0;      // bilinen oyunlarin hepsi kapandiysa

    static int kendiPid;
    static volatile bool kirli = true;
    static WinEvProc kancaCb;

    // ---------------------------------------------------------------- karar (saf; oz test)
    public class Karar
    {
        public bool Durum;            // yazilan son durum
        public int Oturum;            // oyun on plana her gelisinde +1
        public HashSet<long> Bilinen = new HashSet<long>();
        public double UzakBas = -1;   // on planin oyundan uzaklastigi an (sn); -1 = oyunda
        public long SonOn;            // son on plan penceresi

        // fg: on plan penceresi; tamEkran: fg monitoru kapliyor mu (ya da D3D/sunum); canli: pencere hala var mi; t: saniye.
        // Donen: yazilmasi gereken degisiklik var mi.
        public bool Adim(long fg, bool tamEkran, Func<long, bool> canli, double t)
        {
            bool eskiD = Durum; int eskiO = Oturum;
            Bilinen.RemoveWhere(h => !canli(h));
            bool oyunda = false;
            if (fg != 0 && tamEkran) { Bilinen.Add(fg); oyunda = true; }
            else if (fg != 0 && Bilinen.Contains(fg)) oyunda = true;   // kaplamasini bekleme: bilinen oyun on plana geldi
            if (oyunda)
            {
                if (!Durum || (fg != SonOn && UzakBas >= 0)) Oturum++;  // yeni giris (ilk kez ya da bir sure uzakta kalip donus)
                Durum = true; UzakBas = -1;
            }
            else if (Durum)
            {
                if (UzakBas < 0) UzakBas = t;
                if (Bilinen.Count == 0 && t - UzakBas >= KAPANDI_SN) Durum = false;
                else if (t - UzakBas >= CIKIS_SN) Durum = false;
            }
            SonOn = fg;
            return Durum != eskiD || Oturum != eskiO;
        }
    }

    static bool TamEkranMi(IntPtr h)
    {
        try
        {
            int q;
            if (SHQueryUserNotificationState(out q) == 0 && (q == QUNS_RUNNING_D3D_FULL_SCREEN || q == QUNS_PRESENTATION_MODE)) return true;
        }
        catch { }
        if (h == IntPtr.Zero || !IsWindowVisible(h) || IsIconic(h)) return false;
        var sb = new StringBuilder(64); GetClassName(h, sb, 64);
        string c = sb.ToString();
        if (c == "Progman" || c == "WorkerW" || c == "Shell_TrayWnd" || c == "Shell_SecondaryTrayWnd") return false;
        RECT r;
        if (!GetWindowRect(h, out r)) return false;
        IntPtr mon = MonitorFromWindow(h, 2 /*MONITOR_DEFAULTTONEAREST*/);
        var mi = new MONITORINFO(); mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
        if (mon == IntPtr.Zero || !GetMonitorInfo(mon, ref mi)) return false;
        return r.L <= mi.rcMonitor.L && r.T <= mi.rcMonitor.T && r.R >= mi.rcMonitor.R && r.B >= mi.rcMonitor.B;
    }

    static long OnPlan()
    {
        IntPtr h = GetForegroundWindow();
        if (h == IntPtr.Zero) return 0;
        uint p; GetWindowThreadProcessId(h, out p);
        if ((int)p == kendiPid) return 0;   // Overtime'in kendi penceresi ne oyundur ne "uzaklasma"
        return h.ToInt64();
    }

    static void Yaz(string yol, Karar k)
    {
        try { System.IO.File.WriteAllText(yol, (k.Durum ? "1 " : "0 ") + k.Oturum); } catch { }
    }

    static int Main(string[] a)
    {
        if (a.Length >= 1 && a[0] == "--oz-test") return OzTest();
        if (a.Length < 2) return 2;
        string yol = a[0];
        if (!int.TryParse(a[1], out kendiPid)) return 2;
        Process ana; IntPtr ph;
        try { ana = Process.GetProcessById(kendiPid); ph = ana.Handle; } catch { return 0; }
        var k = new Karar();
        var sw = Stopwatch.StartNew();
        kancaCb = (hk, ev, h, io, ic, tid, t) => { kirli = true; };
        IntPtr k1 = IntPtr.Zero, k2 = IntPtr.Zero;
        try
        {
            k1 = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, IntPtr.Zero, kancaCb, 0, 0, WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);
            k2 = SetWinEventHook(EVENT_SYSTEM_MINIMIZEEND, EVENT_SYSTEM_MINIMIZEEND, IntPtr.Zero, kancaCb, 0, 0, WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);
        }
        catch { }
        long fg0 = OnPlan();
        k.Adim(fg0, fg0 != 0 && TamEkranMi(new IntPtr(fg0)), h => IsWindow(new IntPtr(h)), 0);
        Yaz(yol, k);
        while (true)
        {
            uint r = MsgWaitForMultipleObjects(1, new IntPtr[] { ph }, false, 500, 0x4FF /*QS_ALLINPUT*/);
            if (r == 0) break;   // ana surec oldu
            MSG m;
            while (PeekMessage(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessage(ref m); }
            kirli = false;
            long fg = OnPlan();
            bool tam = fg != 0 && TamEkranMi(new IntPtr(fg));
            if (k.Adim(fg, tam, h => IsWindow(new IntPtr(h)), sw.Elapsed.TotalSeconds)) Yaz(yol, k);
        }
        if (k1 != IntPtr.Zero) UnhookWinEvent(k1);
        if (k2 != IntPtr.Zero) UnhookWinEvent(k2);
        return 0;
    }

    // ---------------------------------------------------------------- oz test (pencere yok; yalniz karar mantigi)
    static int hata = 0;
    static void Esit(string ad, object a, object b) { bool ok = a.Equals(b); if (!ok) hata++; Console.WriteLine((ok ? "  ok " : "  X ") + ad + (ok ? "" : ": " + a + " != " + b)); }
    static int OzTest()
    {
        var canli = new HashSet<long> { 100, 200, 300 };
        Func<long, bool> c = h => canli.Contains(h);
        var k = new Karar();
        k.Adim(200, false, c, 0); Esit("masaustu -> 0", k.Durum, false);
        k.Adim(100, true, c, 1); Esit("oyun tam ekran -> 1", k.Durum, true); Esit("oturum 1", k.Oturum, 1);
        k.Adim(200, false, c, 2); Esit("alt-tab tarayici 1 sn -> hala 1", k.Durum, true);
        k.Adim(100, false, c, 3); Esit("oyuna donus (kucuk/kaplamiyor) -> 1 (bilinen oyun)", k.Durum, true); Esit("donus yeni oturum", k.Oturum, 2);
        k.Adim(100, false, c, 3.5); Esit("ayni oturum", k.Oturum, 2);
        double t = 4;
        for (int i = 0; i < 20; i++) { k.Adim(i % 2 == 0 ? 200 : 100, false, c, t); t += 0.3; }
        Esit("hizli alt-tab spam -> hep 1", k.Durum, true);
        k.Adim(200, false, c, 20); k.Adim(200, false, c, 27.9); Esit("7,9 sn uzak -> 1", k.Durum, true);
        k.Adim(200, false, c, 28.1); Esit("8 sn uzak -> 0", k.Durum, false);
        k.Adim(100, false, c, 40); Esit("bilinen oyun yeniden on plana -> aninda 1", k.Durum, true);
        canli.Remove(100);
        k.Adim(200, false, c, 41); k.Adim(200, false, c, 42.1); Esit("oyun kapandi -> 1 sn'de 0", k.Durum, false);
        k.Adim(0, false, c, 43); Esit("on plan yok (Overtime) -> 0 kalir", k.Durum, false);
        var k2 = new Karar();
        k2.Adim(300, true, c, 0); k2.Adim(0, false, c, 1); Esit("Overtime'a tik (fg=0) uzaklasma sayilir ama 8 sn", k2.Durum, true);
        Console.WriteLine(hata == 0 ? "SONUC: TAMAM" : "SONUC: " + hata + " HATA");
        return hata == 0 ? 0 : 1;
    }
}
