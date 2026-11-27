// Overtime gorev cubugu / alt-tab gozcusu.
// Kullanim: gorev_gizle.exe <HWND> <ana PID>
// Ana pencerenin EXSTYLE bayraklarini denetler: WS_EX_TOOLWINDOW ekler, WS_EX_APPWINDOW kaldirir.
// (Godot her bayrak degisiminde -mod gecisi, NO_FOCUS, ALWAYS_ON_TOP- stili sifirlar; bu yuzden gozcu gerekir.)
// KURALLAR: odak almaz, pencereyi aktive etmez (SWP_NOACTIVATE), TOPMOST bayragina ve z-sirasina DOKUNMAZ (SWP_NOZORDER).
// v9a: ayni sureclerin "Overtime..." baslikli DIGER pencereleri (serit hapi, bildirim karti, kart dugmesi, donus hapi) de taranir ve TOOLWINDOW olur
// ("Ad0131n0131 de011fi015ftir" kutusu haric: odak alan gercek bir pencere). NOACTIVATE / tiklama gecirme / TOPMOST bu pencerelerde de degismez.
// v9c: OLAY GUDUMLU + SESSIZ. Kararli durumda hicbir Win32 YAZMA cagrisi yapilmaz (SetWL / SetWindowPos / ShowWindow / DeleteTab = 0):
//   - Yazma yalniz stil GERCEKTEN yanlissa (TOOLWINDOW yok ya da APPWINDOW var) yapilir; yalniz bayrak farki icin.
//   - DeleteTab yalniz stili biz degistirdiysek ya da ilk kez; SW_HIDE/SW_SHOWNA yalniz ilk kez ve yalniz pencere ekran disindaysa.
//   - SetWinEventHook(EVENT_OBJECT_SHOW, ana surec): yeni pencere gorununce HEMEN denetler. Kanca kurulamazsa 150 ms yoklamaya duser.
//   - Kancali modda emniyet yoklamasi 500 ms (yalniz OKUMA: GetWindowLongPtr/EnumWindows); Godot stili kancasiz sifirlarsa en gec 500 ms'de duzelir.
//   - OFIS_GOZCU_LOG=<dosya> ayarliysa sayaclar (setwl/setpos/show/deltab/kontrol/olay) 1 sn'de bir dosyaya yazilir (olcum).
// v10.5 D6 BELLEK KIRPMA: acilistan 45 sn sonra ana surecin calisma kumesi bir kez bosaltilir (EmptyWorkingSet; pencereye dokunmaz).
//   Acilista dokunulup bir daha kullanilmayan sayfalar fiziksel RAM'den cikar (olcum: WS 219 -> ~82 MB kararli; Private/commit degismez).
//   Sonra 30 dk'da bir yalniz WS kararli tabanin 40 MB ustundeyse tekrar. OFIS_KIRP=0 kapatir. Sayac: kirp.
// Ana surec olunce (ya da pencere yok olunca) cikar. Derleme (konsolsuz):
//   C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe -target:winexe -optimize+ -out:gorev_gizle.exe gorev_gizle.cs
using System;
using System.Diagnostics;
using System.Text;
using System.Runtime.InteropServices;

static class GorevGizle
{
    const int GWL_EXSTYLE = -20;
    const long WS_EX_TOOLWINDOW = 0x80L;
    const long WS_EX_APPWINDOW = 0x40000L;
    const uint SWP_NOSIZE = 0x1, SWP_NOMOVE = 0x2, SWP_NOZORDER = 0x4, SWP_NOACTIVATE = 0x10, SWP_FRAMECHANGED = 0x20;
    const int SW_HIDE = 0, SW_SHOWNA = 8;
    const int ARALIK_YOKLAMA = 150;   // kanca yoksa
    const int ARALIK_EMNIYET = 500;   // kanca varsa (yalniz okuma)
    const uint EVENT_OBJECT_SHOW = 0x8002;

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] static extern IntPtr SetWL(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    delegate void WinEvProc(IntPtr hook, uint ev, IntPtr hwnd, int idObj, int idChild, uint tid, uint time);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr m, WinEvProc p, uint pid, uint tid, uint f);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr h);
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr h; public uint m; public IntPtr w, l; public uint t; public int x, y; }
    [DllImport("user32.dll")] static extern bool PeekMessage(out MSG m, IntPtr h, uint a, uint b, uint remove);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);
    [DllImport("user32.dll")] static extern uint MsgWaitForMultipleObjects(uint n, IntPtr[] handles, bool all, uint ms, uint mask);

    // Gorev cubugu dugmesini kaldirmak icin (explorer varsa). Yoksa / basarisizsa sessizce gecilir.
    [ComImport, Guid("56FDF342-FD6D-11d0-958A-006097C9A090"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ITaskbarList { [PreserveSig] int HrInit(); [PreserveSig] int AddTab(IntPtr h); [PreserveSig] int DeleteTab(IntPtr h); [PreserveSig] int ActivateTab(IntPtr h); [PreserveSig] int SetActiveAlt(IntPtr h); }
    [ComImport, Guid("56FDF344-FD6D-11d0-958A-006097C9A090")] class TaskbarListSinifi { }

    // olcum sayaclari
    static long nSetWL, nSetPos, nShow, nDelTab, nKontrol, nOlay, nKirp;
    [DllImport("psapi.dll")] static extern bool EmptyWorkingSet(IntPtr h);
    const int KIRP_ILK_SN = 45, KIRP_ARALIK_SN = 1800, KIRP_ESIK_MB = 40;
    static bool kirpAcik = Environment.GetEnvironmentVariable("OFIS_KIRP") != "0";
    static double kirpTabanOlc = 0, kirpKontrol = KIRP_ILK_SN;
    static long kirpTaban = -1;
    // v10.5 D6: ilk kirpma kosulsuz (acilistan 45 sn sonra); 60 sn sonra kararli WS taban olarak olculur;
    // sonra 30 dk'da bir yalniz WS taban + 40 MB'i astiysa tekrar.
    static void Kirp(Process ana, IntPtr ph, double t)
    {
        if (!kirpAcik) return;
        if (kirpTabanOlc > 0 && t >= kirpTabanOlc)
        {
            try { ana.Refresh(); kirpTaban = ana.WorkingSet64; } catch { kirpTaban = 0; }
            kirpTabanOlc = 0; kirpKontrol = t + KIRP_ARALIK_SN;
            return;
        }
        if (kirpTabanOlc > 0 || t < kirpKontrol) return;
        bool gerek = kirpTaban < 0;
        if (!gerek)
        {
            long ws = 0; try { ana.Refresh(); ws = ana.WorkingSet64; } catch { }
            gerek = kirpTaban > 0 && ws > kirpTaban + KIRP_ESIK_MB * 1048576L;
        }
        if (gerek) { try { if (EmptyWorkingSet(ph)) nKirp++; } catch { } kirpTabanOlc = t + 60; }
        else kirpKontrol = t + KIRP_ARALIK_SN;
    }
    static DateTime sonLog = DateTime.MinValue;
    static readonly DateTime t0 = DateTime.Now;
    static volatile bool kirli = true;     // true: bir sonraki turda tam denetim (ilk tur + kanca olayi)
    static WinEvProc kancaCb;              // GC'ye kaptirma

    static void Log()
    {
        string y = Environment.GetEnvironmentVariable("OFIS_GOZCU_LOG");
        if (y == null || (DateTime.Now - sonLog).TotalSeconds < 1) return;
        sonLog = DateTime.Now;
        try { System.IO.File.WriteAllText(y, string.Format("setwl={0} setpos={1} show={2} deltab={3} kontrol={4} olay={5} ms={6} kirp={7}", nSetWL, nSetPos, nShow, nDelTab, nKontrol, nOlay, (long)(DateTime.Now - t0).TotalMilliseconds, nKirp)); } catch { }
    }

    // Stil zaten dogruysa HICBIR sey yapmaz ve false doner. Yanlissa yalniz bayraklari duzeltir (konum/boyut/z/aktivasyon degismez) ve true doner.
    static bool StilDuzelt(IntPtr h)
    {
        long ex = GetWL(h, GWL_EXSTYLE).ToInt64();
        long yeni = (ex | WS_EX_TOOLWINDOW) & ~WS_EX_APPWINDOW;
        if (yeni == ex) return false;
        nSetWL++; SetWL(h, GWL_EXSTYLE, new IntPtr(yeni));
        nSetPos++; SetWindowPos(h, IntPtr.Zero, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
        return true;
    }

    static void SekmeSil(ITaskbarList tbl, IntPtr h)
    {
        if (tbl == null) return;
        nDelTab++;
        try { tbl.DeleteTab(h); } catch { }
    }

    [STAThread]
    static int Main(string[] a)
    {
        if (a.Length < 2) return 2;
        long hv; int pid;
        if (!TryHwnd(a[0], out hv) || !int.TryParse(a[1], out pid)) return 2;
        IntPtr hwnd = new IntPtr(hv);
        Process ana;
        try { ana = Process.GetProcessById(pid); } catch { return 0; }
        IntPtr ph;
        try { ph = ana.Handle; } catch { return 0; }
        ITaskbarList tbl = null;
        try { tbl = (ITaskbarList)new TaskbarListSinifi(); if (tbl.HrInit() != 0) tbl = null; } catch { tbl = null; }
        // yeni pencere gorununce hemen denetle (kanca bu thread'in mesaj dongusunde calisir)
        kancaCb = (hk, ev, h, io, ic, tid, t) => { if (io == 0) { nOlay++; kirli = true; } };
        IntPtr kanca = IntPtr.Zero;
        try { kanca = SetWinEventHook(EVENT_OBJECT_SHOW, EVENT_OBJECT_SHOW, IntPtr.Zero, kancaCb, (uint)pid, 0, 0); } catch { kanca = IntPtr.Zero; }
        uint bekle = (uint)(kanca != IntPtr.Zero ? ARALIK_EMNIYET : ARALIK_YOKLAMA);
        bool ilk = true;
        Stopwatch saat = Stopwatch.StartNew();
        while (true)
        {
            // ana surec oldu -> cik (WAIT_OBJECT_0 = 0); mesaj geldi (1) -> kanca geri cagrilarini isle; zaman asimi (258) -> emniyet yoklamasi
            uint r = MsgWaitForMultipleObjects(1, new IntPtr[] { ph }, false, bekle, 0x4FF /*QS_ALLINPUT*/);
            if (r == 0) break;
            MSG m;
            while (PeekMessage(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessage(ref m); }
            if (!IsWindow(hwnd)) break;
            Kirp(ana, ph, saat.Elapsed.TotalSeconds);
            nKontrol++;
            Log();
            if (kanca == IntPtr.Zero) kirli = true;                       // kancasiz: her turda (150 ms) oku
            else if (r != 258 && !kirli) continue;                         // yalniz mesaj geldi, bizi ilgilendirmiyor
            kirli = false;
            EkPencereler(hwnd, pid, tbl);
            bool degisti = StilDuzelt(hwnd);
            if (degisti) SekmeSil(tbl, hwnd);
            if (ilk)
            {
                if (!degisti) SekmeSil(tbl, hwnd);   // ilk kez: stil zaten dogru olsa da gorev cubugundan bir kez sil
                // Ilk duzeltme: pencere ekran disindaysa (acilis / bildirim modu) gorev cubugunu tazelemek icin gizle-goster (odak almaz: SW_SHOWNA).
                RECT rc;
                if (IsWindowVisible(hwnd) && GetWindowRect(hwnd, out rc) && (rc.L < -1000 || rc.T < -1000 || (rc.R - rc.L) <= 1))
                {
                    nShow += 2;
                    ShowWindow(hwnd, SW_HIDE);
                    ShowWindow(hwnd, SW_SHOWNA);
                }
                ilk = false;
            }
        }
        if (kanca != IntPtr.Zero) UnhookWinEvent(kanca);
        return 0;
    }

    // Ayni surecin gorunur, "Overtime" ile baslayan diger ust duzey pencerelerini TOOLWINDOW yapar (APPWINDOW kaldirilir). Yalniz yanlis stilde yazar.
    static void EkPencereler(IntPtr ana, int pid, ITaskbarList tbl)
    {
        EnumWindows((h, l) =>
        {
            if (h == ana) return true;
            uint p; GetWindowThreadProcessId(h, out p);
            if ((int)p != pid || !IsWindowVisible(h)) return true;
            // ucuz on eleme: stil zaten dogruysa basligi hic okuma
            long ex = GetWL(h, GWL_EXSTYLE).ToInt64();
            if (((ex | WS_EX_TOOLWINDOW) & ~WS_EX_APPWINDOW) == ex) return true;
            var sb = new StringBuilder(128); GetWindowText(h, sb, 128);
            string t = sb.ToString();
            if (!t.StartsWith("Overtime") || t.Contains("Adını değiştir")) return true;
            if (StilDuzelt(h)) SekmeSil(tbl, h);
            return true;
        }, IntPtr.Zero);
    }

    static bool TryHwnd(string s, out long v)
    {
        if (s.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) return long.TryParse(s.Substring(2), System.Globalization.NumberStyles.HexNumber, null, out v);
        return long.TryParse(s, out v);
    }
}
