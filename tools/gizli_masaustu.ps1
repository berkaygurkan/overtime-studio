# Bir programı Windows'un AYRI ve görünmez bir masaüstünde (WinSta0\ofis_test) başlatır.
# O masaüstündeki pencereler kullanıcının ekranına çıkamaz, odak çalamaz (tam ekran oyun alt-tab olmaz).
# Kullanım (dot-source): . "$PSScriptRoot\gizli_masaustu.ps1"; $pid = Start-GizliMasaustu $exe $argumanlar $calismaKlasoru $logYolu
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class GizliMasaustu {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  struct STARTUPINFO { public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
    public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags; public short wShowWindow, cbReserved2;
    public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError; }
  [StructLayout(LayoutKind.Sequential)] struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
  [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  static extern IntPtr CreateDesktop(string name, IntPtr dev, IntPtr mode, int flags, uint access, IntPtr sa);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  static extern bool CreateProcess(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public static int Baslat(string cmd, string dir) {
    IntPtr d = CreateDesktop("ofis_test", IntPtr.Zero, IntPtr.Zero, 0, 0x10000000u /*GENERIC_ALL*/, IntPtr.Zero);
    if (d == IntPtr.Zero) throw new Exception("CreateDesktop hata " + Marshal.GetLastWin32Error());
    var si = new STARTUPINFO(); si.cb = Marshal.SizeOf(si); si.lpDesktop = "WinSta0\\ofis_test";
    PROCESS_INFORMATION pi;
    // CREATE_NO_WINDOW (konsol penceresi de açılmasın)
    if (!CreateProcess(null, cmd, IntPtr.Zero, IntPtr.Zero, false, 0x08000000u, IntPtr.Zero, dir, ref si, out pi))
      throw new Exception("CreateProcess hata " + Marshal.GetLastWin32Error());
    CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
    return pi.dwProcessId;  // masaüstü tanıtıcısı kasıtlı açık kalır (süreç bitene kadar)
  }
}
"@

function Start-GizliMasaustu([string]$exe, [string]$argumanlar, [string]$klasor, [string]$log) {
  # Testler SESSİZ: gerçek ses aygıtı yerine Dummy sürücü (kullanıcı test seslerini duymasın). Ses sayaçları yine çalışır.
  if ($argumanlar -notmatch '--audio-driver') { $argumanlar = "--audio-driver Dummy $argumanlar" }
  # Çıktıyı dosyaya almak için cmd üzerinden yönlendir
  $cmd = "cmd.exe /c `"`"$exe`" $argumanlar > `"$log`" 2>&1`""
  return [GizliMasaustu]::Baslat($cmd, $klasor)
}
