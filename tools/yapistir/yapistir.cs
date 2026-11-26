// Overtime yapistirma yardimcisi (v9.4).
// Kullanim: yapistir.exe   (arguman yok)
// Davranis: en cok 3 sn bekler; on plandaki pencerenin surec adi "claude" olunca 400 ms daha bekler (sayfa gecisi),
// ardindan HALA claude on plandaysa SendInput ile YALNIZ Ctrl+V gonderir ve cikar.
// On plan Claude degilse HICBIR TUS GONDERMEZ. ENTER ASLA GONDERILMEZ (son onay kullanicinin).
// Metin zaten panoda (Overtime DisplayServer.clipboard_set ile koyar); bu arac yalnizca Ctrl+V yollar.
// Derleme (konsolsuz): C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /optimize+ /out:yapistir.exe yapistir.cs
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

static class Yapistir
{
    const int BEKLE_MS = 3000;
    const int SAYFA_MS = 400;
    const int ARALIK_MS = 50;
    const uint INPUT_KEYBOARD = 1;
    const uint KEYEVENTF_KEYUP = 0x2;
    const ushort VK_CONTROL = 0x11;
    const ushort VK_V = 0x56;

    [StructLayout(LayoutKind.Sequential)]
    struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)]
    struct INPUTUNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)]
    struct INPUT { public uint type; public INPUTUNION u; }

    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] p, int size);

    static bool ClaudeOnPlanda()
    {
        try
        {
            IntPtr h = GetForegroundWindow();
            if (h == IntPtr.Zero) return false;
            uint pid;
            GetWindowThreadProcessId(h, out pid);
            if (pid == 0) return false;
            using (Process p = Process.GetProcessById((int)pid))
                return string.Equals(p.ProcessName, "claude", StringComparison.OrdinalIgnoreCase);
        }
        catch { return false; }
    }

    static INPUT Tus(ushort vk, bool yukari)
    {
        INPUT i = new INPUT();
        i.type = INPUT_KEYBOARD;
        i.u.ki.wVk = vk;
        i.u.ki.dwFlags = yukari ? KEYEVENTF_KEYUP : 0;
        return i;
    }

    [STAThread]
    static int Main(string[] args)
    {
        Stopwatch sw = Stopwatch.StartNew();
        bool bulundu = false;
        while (sw.ElapsedMilliseconds < BEKLE_MS)
        {
            if (ClaudeOnPlanda()) { bulundu = true; break; }
            Thread.Sleep(ARALIK_MS);
        }
        if (!bulundu) return 1;                 // Claude on planda degil: tus yok
        Thread.Sleep(SAYFA_MS);                 // oturum sayfasi acilirken
        if (!ClaudeOnPlanda()) return 1;        // arada baska pencereye gecildiyse: tus yok
        INPUT[] g = new INPUT[] { Tus(VK_CONTROL, false), Tus(VK_V, false), Tus(VK_V, true), Tus(VK_CONTROL, true) };
        SendInput((uint)g.Length, g, Marshal.SizeOf(typeof(INPUT)));
        return 0;
    }
}
