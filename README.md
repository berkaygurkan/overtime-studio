# Overtime

**Claude Code oturumların için küçük bir 8-bit ofis binası.** Masaüstünün köşesinde duran, her projeni bir kat, her Claude oturumunu bir müdür,
her subagent'ı masada çalışan bir işçi olarak gösteren minik bir Godot uygulaması. Claude seni beklerse kat kehribar yanar, köşede küçük bir kart çıkar;
karta tıklarsan Claude'da o oturum açılır.

*A tiny always-on-top 8-bit office building for your Claude Code sessions: one floor per project, managers = sessions, workers = subagents.
Read-only, no tokens, no network. Windows today, macOS build untested. Turkish UI.*

- **Salt okunur:** yalnız `~/.claude/projects/` altındaki oturum kayıtlarını okur. Hiçbir şeye yazmaz, token harcamaz, internete bağlanmaz.
- **Rahatsız etmez:** odak çalmaz, oyun/film tam ekranken kendiliğinden "yalnız bildirim" moduna geçer, düşük CPU (~%3 plaza, <%1 bildirim).
- **Üç mod:** Plaza (bina) · Şerit (ekranın üstünde ince hap) · Yalnız bildirim (köşe kartı + ses).
- **Mesai Defteri:** bugün/hafta/ay kim ne kadar çalıştı (≈), ayın çalışanı, CSV.

## Hızlı kurulum

### Windows (hazır exe)
1. [Releases](../../releases) sayfasından `Overtime_vX_windows.zip`'i indir, bir klasöre çıkar (4 exe aynı klasörde kalmalı).
2. `Overtime.exe`'yi aç. SmartScreen "korudu" derse: **Ek bilgi → Yine de çalıştır** (exe'ler imzasız).
3. Katlar, Claude Code'da çalıştığın proje klasörlerinden kendiliğinden oluşur.

### Kaynaktan çalıştır (Windows / macOS)
1. [Godot 4.7.2](https://godotengine.org/download/archive/) (standart, .NET olmayan sürüm) indir.
2. `git clone https://github.com/muratcanpayir/overtime-studio.git`
3. Godot'ta **Import → `project.godot`** seç, ilk açılışta içe aktarmayı bekle, **Run (F5)**.
   Komut satırından: `godot --path overtime-studio` (ilk kez: `godot --headless --path overtime-studio --import`).
4. Exe/uygulama üretmek: Godot → Project → Export → **"Windows Dagitim"** ya da **"macOS"** preset'i
   (export şablonlarını Godot "Manage Export Templates"tan indir). Ayrıntı: [docs/GELISTIRICI.md](docs/GELISTIRICI.md).

> **macOS:** kod macOS yollarına uyarlandı (`scripts/platform_yol.gd`) ama gerçek bir Mac'te **henüz denenmedi**. Windows'a özgü üç yardımcı
> (görev çubuğu gizleme, otomatik yapıştırma, tam ekran algılama) Mac'te kendiliğinden kapalıdır. Deneme listesi: [docs/TASARIM_MAC.md](TASARIM_MAC.md).
> İmzasız `.app` ilk açılışta engellenirse: Finder'da sağ tık → **Aç**, ya da `xattr -dr com.apple.quarantine Overtime.app`.

## Kullanım
| Ne | Nasıl |
|---|---|
| Bir projenin ofisine gir | Kata tıkla |
| Oturumun ayrıntısı, son mesajı, planı | Kişiye (müdüre) tıkla |
| Claude'a cevap / oturumu aç | Detayda "✎ Claude'a cevap yaz…" ya da "↗ Oturumu aç"; bildirim kartına tıkla |
| Kat adı, renk, logo, maket, gruplama | Kata sağ tık → "Kat adını değiştir…", "Şunun altına al", "Ofisini düzenle…" |
| Oturum yanlış katta | Kişiye sağ tık → "Başka kata taşı" |
| Mod değiştir | Binanın üstüne gel → Şerit / Bildirim; ya da tepsi simgesi |
| Şerit/bildirimden geri dön | Tepsi simgesi (saatin yanındaki ^ altında olabilir) ya da fareyi ekranın sağ alt köşesine götür |
| Bina ne anlatıyor? | Sağ tık → "Nasıl okunur?" (lejant) |

## Ayarlar ve gizlilik
- Senin ayarların: `%APPDATA%\Godot\app_userdata\Overtime\ofis_ayarlar.json` (macOS: `~/Library/Application Support/Godot/app_userdata/Overtime/`).
  Arayüzden yaptığın her değişiklik buraya yazılır.
- `ayarlar.json`: herkes için genel varsayılanlar (çalışan isim havuzu, eşikler).
- `ayarlar_kisisel.json` (isteğe bağlı, **repoda yok**): proje → kat eşlemelerini dosyayla vermek istersen `ayarlar_kisisel.ornek.json`'u kopyala.
  Dağıtım exe'sine girmez.
- Uygulama yalnız okur: `~/.claude/projects/**` (transcript JSONL, `subagents/*.meta.json`) ve Claude masaüstü uygulamasının oturum eşlemesi
  ("Oturumu aç" için). Hiçbir veriyi dışarı göndermez.

## Geliştirici / yapay zekâ asistanı için
Mimari, dosya haritası, kurallar (odak güvenliği, test güvenliği), testlerin nasıl koşulacağı ve veri sözleşmesi:
**[docs/GELISTIRICI.md](docs/GELISTIRICI.md)**. Kod ve yorumlar Türkçedir.

## Lisans
Henüz lisans eklenmedi: kodu inceleyebilir ve kendi kullanımın için derleyebilirsin; yeniden dağıtım için sahibine sor.
Font: Nunito (SIL Open Font License, `fonts/Nunito_OFL.txt`).
