# Windows "ön plan kilidi" (ForegroundLockTimeout) kontrolü. v9.6.2 teşhisi: WhatsApp bildirimine tıklayınca WhatsApp öne gelmiyordu;
# çalışma anındaki değer 2147483647 (sonsuz) idi, kayıt defteri 200000. Overtime bu değeri DEĞİŞTİRMEZ (25 dk izlendi).
# Kullanım:
#   .\tools\on_plan_kilidi.ps1            -> yalnız oku
#   .\tools\on_plan_kilidi.ps1 -Duzelt    -> Windows varsayılanına (200000 ms) al (kalıcı değil; oturum kapanınca kayıt defteri değeri geçerli)
#   .\tools\on_plan_kilidi.ps1 -Izle 60   -> 60 dk boyunca değişirse saat + o sırada yeni açılan süreçleri yazar (suçluyu bulmak için)
param([switch]$Duzelt, [int]$Izle = 0)
Add-Type -Namespace OnPlan -Name K -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, out uint v, uint f);
[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, IntPtr p, uint f);
'@
function Oku { $v = [uint32]0; [OnPlan.K]::SystemParametersInfo(0x2000, 0, [ref]$v, 0) | Out-Null; return $v }
$v = Oku
$kd = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').ForegroundLockTimeout
"Su an: $v ms   Kayit defteri: $kd ms   " + $(if ($v -gt 1000000) { "-> SONSUZ: bildirime tiklaninca uygulamalar one gelemeyebilir" } else { "-> normal" })
if ($Duzelt) {
  [OnPlan.K]::SystemParametersInfo(0x2001, 0, [IntPtr]200000, 0) | Out-Null
  "Duzeltildi: $(Oku) ms"
}
if ($Izle -gt 0) {
  $once = Oku; $prev = (Get-Process).Id; $bitis = (Get-Date).AddMinutes($Izle)
  "Izleniyor ($Izle dk)..."
  while ((Get-Date) -lt $bitis) {
    Start-Sleep -Seconds 1
    $now = Get-Process; $yeni = $now | Where-Object { $prev -notcontains $_.Id }
    $v = Oku
    if ($v -ne $once) { "$(Get-Date -f HH:mm:ss) DEGISTI $once -> $v ; son yeni surecler: $(($yeni | ForEach-Object ProcessName) -join ', ')"; $once = $v }
    $prev = $now.Id
  }
}
