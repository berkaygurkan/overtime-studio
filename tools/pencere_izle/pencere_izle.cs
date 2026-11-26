// v9.6.1 test düzeneği: gizli masaüstündeki (WinSta0\ofis_test) Overtime pencerelerini 50 ms'de bir örnekler ve oyun/film profili
// senaryosunu (durum dosyası) kendisi yazar. YALNIZ OKUR (pencerelere dokunmaz). Gerçek ekranla ilgisi yok.
// Kullanım: pencere_izle.exe <durum dosyası> <senaryo: tek|spam> <çıktı.txt>
// Ölçüm: "ihlal" = durum 1 iken (geçiş payı 600 ms sonrası) ekranda görünen + TOPMOST bir Overtime penceresi (DXGI tam ekranı engelleyebilir).
//        tepki = "1" yazıldıktan sonra ekranda TOPMOST pencere kalmayana kadar geçen süre.
// Derleme: csc -target:exe -out:pencere_izle.exe pencere_izle.cs
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

static class Izle
{
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr OpenDesktop(string n, uint f, bool inh, uint acc);
    [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr d, EnumProc p, IntPtr l);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] static extern IntPtr GetWL(IntPtr h, int i);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    const long WS_EX_TOPMOST = 0x8L;

    static IntPtr masa;
    static int ekW, ekH;

    // ekranda görünen TOPMOST pencereler (başlık listesi) ve ekranda görünen tüm pencereler sayısı
    static void Ornekle(out List<string> ustte, out int gorunen)
    {
        var u = new List<string>(); int g = 0;
        EnumDesktopWindows(masa, (h, l) =>
        {
            if (!IsWindowVisible(h)) return true;
            RECT r; if (!GetWindowRect(h, out r)) return true;
            if (r.R - r.L <= 2 || r.B - r.T <= 2) return true;                 // 1x1 gizli pencere
            if (r.R <= 0 || r.B <= 0 || r.L >= ekW || r.T >= ekH) return true;  // ekran dışı
            var sb = new StringBuilder(128); GetWindowText(h, sb, 128);
            string t = sb.ToString();
            if (!t.StartsWith("Overtime")) return true;
            g++;
            long ex = GetWL(h, -20).ToInt64();
            if ((ex & WS_EX_TOPMOST) != 0) u.Add(t + "@" + r.L + "," + r.T + " " + (r.R - r.L) + "x" + (r.B - r.T) + ((ex & 0x08000000L) != 0 ? " [NOACTIVATE]" : " [AKTIF-EDILEBILIR]"));
            return true;
        }, IntPtr.Zero);
        ustte = u; gorunen = g;
    }

    static int Main(string[] a)
    {
        if (a.Length < 3) return 2;
        string dosya = a[0], senaryo = a[1], cikti = a[2];
        masa = OpenDesktop("ofis_test", 0, false, 0x0001 | 0x0040 /*READOBJECTS|ENUMERATE*/);
        if (masa == IntPtr.Zero) { File.WriteAllText(cikti, "HATA: ofis_test masaüstü açılamadı"); return 3; }
        ekW = GetSystemMetrics(0); ekH = GetSystemMetrics(1);
        // zaman çizelgesi: (sn, içerik)
        var plan = new List<KeyValuePair<double, string>>();
        plan.Add(new KeyValuePair<double, string>(0, "0 0"));
        if (senaryo == "tek")
        {
            plan.Add(new KeyValuePair<double, string>(8, "1 1"));
            plan.Add(new KeyValuePair<double, string>(13, "0 1"));
            plan.Add(new KeyValuePair<double, string>(18, "1 2"));
            plan.Add(new KeyValuePair<double, string>(23, "0 2"));
        }
        else
        {
            double t = 8; int o = 1;
            for (int i = 0; i < 30; i++) { plan.Add(new KeyValuePair<double, string>(t, (i % 2 == 0 ? "1 " : "0 ") + o)); if (i % 2 == 0) o++; t += 0.35; }
            plan.Add(new KeyValuePair<double, string>(t + 0.5, "1 " + (o + 1)));
            plan.Add(new KeyValuePair<double, string>(t + 4.5, "0 " + (o + 1)));
        }
        double son = plan[plan.Count - 1].Key + 5.0;
        var sw = Stopwatch.StartNew();
        var log = new StringBuilder();
        int pi = 0; string durum = "0"; double degisim = 0;
        int ornek = 0, ihlal = 0; double enKotuTepki = 0; double bekleyenTepki = -1;
        var gecisler = new List<string>();
        int sonUst = -1;
        while (sw.Elapsed.TotalSeconds < son)
        {
            double t = sw.Elapsed.TotalSeconds;
            while (pi < plan.Count && plan[pi].Key <= t)
            {
                File.WriteAllText(dosya, plan[pi].Value);
                durum = plan[pi].Value.Split(' ')[0]; degisim = t;
                if (durum == "1") bekleyenTepki = t;
                log.AppendLine(string.Format("{0:F2} YAZ {1}", t, plan[pi].Value));
                pi++;
            }
            List<string> u; int g;
            Ornekle(out u, out g);
            ornek++;
            if (u.Count != sonUst) { log.AppendLine(string.Format("{0:F2} ustte={1} gorunen={2} {3}", t, u.Count, g, string.Join(" | ", u))); sonUst = u.Count; }
            if (durum == "1")
            {
                if (u.Count == 0 && bekleyenTepki >= 0) { enKotuTepki = Math.Max(enKotuTepki, t - bekleyenTepki); bekleyenTepki = -1; }
                if (u.Count > 0 && t - degisim > 0.6) ihlal++;
            }
            System.Threading.Thread.Sleep(50);
        }
        if (bekleyenTepki >= 0) enKotuTepki = 99;
        List<string> u2; int g2; Ornekle(out u2, out g2);
        log.Insert(0, string.Format("SONUC senaryo={0} ornek={1} ihlal={2} en_kotu_tepki_sn={3:F2} son_ustte={4} son_gorunen={5}\n", senaryo, ornek, ihlal, enKotuTepki, u2.Count, g2));
        File.WriteAllText(cikti, log.ToString());
        return 0;
    }
}
