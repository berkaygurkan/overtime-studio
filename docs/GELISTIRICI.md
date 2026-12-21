# Overtime: geliştirici rehberi (insan ve yapay zekâ asistanı için)

Bu belge, projeyi ilk kez açan birinin (ya da onun Claude/Opus'unun) kodu güvenle okuyup değiştirebilmesi için yazıldı.
Kod, yorumlar ve arayüz metni Türkçedir. Motor: **Godot 4.7.2** (GDScript, .NET yok). Platform: Windows (ana), macOS (kaynak/export smoke testli).

## 1. Ürün ne yapar, ne yapmaz
- Claude Code, Codex, OpenCode ve Antigravity oturumlarını okur ve şirket/proje başına bir **kat** olarak gösterir. Kattaki **müdür** bir ana oturumdur, **işçiler** onun subagent'larıdır.
- **Salt okunur:** Claude transcript'leri, Codex rollout JSONL, OpenCode SQLite ve Antigravity metadata/konuşma depolarını okur. **Bu dosyalara asla yazmaz.**
  Sağlayıcı ayrıştırması `scripts/*_adaptor.gd`, birleştirme `scripts/coklu_okuyucu.gd`; sözleşme `VERI_SOZLESMESI.md`.
- **Rahatsız etmez:** odak çalmaz, varsayılan olarak hep üstte durur, düşük CPU kullanır. Kullanıcı oyun oynarken açık kalır; tam ekran oyun/film algılanınca yalnız bildirim moduna geçer.
- Tek yazma yeri kullanıcı ayar dosyasıdır: `user://ofis_ayarlar.json`.
  Windows: `%APPDATA%\Godot\app_userdata\Overtime\`. macOS: `~/Library/Application Support/Godot/app_userdata/Overtime/`.
- Claude'a yalnız kullanıcı tıklayınca dokunur: `claude://code/continue?session=local_…` bağlantısını açar. İstenirse cevap metnini panoya kopyalar
  ve (yalnız Windows) Claude ön plandaysa Ctrl+V yollar. **Enter'a asla basmaz;** göndermeyi kullanıcı onaylar.

## 2. Dosya haritası
| Dosya | Görev |
|---|---|
| `scenes/uygulama.tscn` + `scripts/uygulama.gd` | Ana sahne: pencere, modlar (plaza / şerit / bildirim), menüler, gezinme (Plaza → Ofis → Detay), ayar dosyası, veri turu |
| `scripts/coklu_okuyucu.gd`, `scripts/*_adaptor.gd` | **Çok sağlayıcılı veri kaynağı.** Claude/Codex/OpenCode/Antigravity kayıtlarını normalize eder |
| `scripts/okuyucu.gd` | Claude parser'ı ve ortak kat/grup/isimlendirme mantığı |
| `scripts/ayar_kaynak.gd` | Ayar katmanları: `res://ayarlar.json` (genel) → `res://ayarlar_kisisel.json` (isteğe bağlı, repoda yok) → kullanıcı dosyası |
| `scripts/platform_yol.gd` | Windows/macOS yol farkları (ev, geçici klasör, Claude-Data kökü, kısayol metni). Yeni kod ortam değişkenini doğrudan okumamalı, bunu kullanmalı |
| `scripts/sahne_plaza.gd`, `plaza_parca.gd` | 3B plaza (ada + katlar, kesit/kapalı görünüm, kat plakası rozetleri) |
| `scripts/sahne_ofis.gd`, `modeller.gd`, `maketler.gd` | Ofis içi diorama: kodla üretilen low-poly kişiler/mobilya, maket ziyareti |
| `scripts/detay.gd` | Müdür detay kartı (plan, son mesaj, işçiler, cevap/oturum aç düğmeleri) |
| `scripts/serit.gd` | Şerit modu (iki satırlı hap) |
| `scripts/bildirim.gd`, `kart.gd`, `kart_dugme.gd` | Köşe bildirim kartları (native Window, odak almaz; müdürün `local_id`'si varsa tıklayınca oturumu açar) |
| `scripts/olaylar.gd` | Ardışık iki taramadan olay üretir (bekliyor / bitti / işçi bitti / takıldı) |
| `scripts/oyun_profili.gd` | Tam ekran algılama (Windows yardımcısı `tam_ekran.exe` ile) |
| `scripts/puantaj.gd`, `puantaj_pano.gd`, `kariyer_karti.gd`, `yogunluk.gd` | Mesai Defteri (çalışma süreleri ≈), kariyer kartı, ofis yoğunluğu; Claude dosyaları + normalize sağlayıcı kayıtları |
| `scripts/isimler.gd` | Kalıcı çalışan adları (müdür/işçi) |
| `scripts/ofis_duzenle.gd` | "Ofisini düzenle" paneli (ad, renk, logo, maket teması) |
| `scripts/yazi.gd` | 2B yazı katmanı, durum dili (`Yazi.DURUM`), metin temizleme (`duz`, `duz_satirli`, `ilk_cumle`) |
| `scripts/tepsi.gd` | Tepsi simgesi ve menüsü |
| `tools/gorev_gizle/`, `tools/yapistir/`, `tools/tam_ekran/` | Küçük C# Windows yardımcıları (kaynak `.cs`; derleme aşağıda). Mac'te çalışmaz, kodda `OS.get_name()=="Windows"` korumalı |
| `ayarlar.json` | Genel varsayılanlar (isim havuzu, bağlam eşikleri, gizli klasörler) |
| `ayarlar_kisisel.ornek.json` | Kişisel eşleme örneği; kopyası `ayarlar_kisisel.json` git'e girmez |
| `TASARIM_V*.md`, `TASARIM_MAC.md`, `BRANDING.md` | Sürüm sürüm tasarım kararları |
| `QA_KONTROL_LISTESI.md` | Her sürümde zorunlu QA maddeleri |

## 3. Değiştirilmemesi gereken kurallar
1. **Salt okunur:** `~/.claude`, `~/.codex`, `~/.local/share/opencode` ve `~/.gemini/antigravity-cli` sağlayıcı verisine yazma, silme ya da taşıma yapılmaz. `~/.claude/settings.json` (hook) değişikliği yalnız isteğe bağlı Claude hook köprüsündedir (`scripts/hook_kopru.gd`): kullanıcı diyalogda farkı görüp onaylarsa yazılır, kapatınca geri alınır (değişmediyse bayt bayt). Testler `OFIS_HOOK_SETTINGS` ile geçici dosya kullanır; `OFIS_TEST=1` iken override yoksa yazma reddedilir.
2. **Odak güvenliği:** Godot, odaklanabilir bir pencerede bayrak değişince (hep üstte, no_focus) `SetWindowPos`'u `SWP_NOACTIVATE` olmadan çağırır ve pencereyi aktif eder.
   - Plaza bu yüzden varsayılan olarak **odaksızdır** (`NO_FOCUS=true`). Kullanıcı tıklayınca `odak_al()`, uygulama odağı kaybedince `odak_birak()` çağrılır.
   - Kendiliğinden yapılan her bayrak değişikliğinden önce pencere odaksız olmalı.
   - Odak kendi küçük kutumuza (cevap / kat adı / isim) geçerse ana pencere bayrak değiştirmez (`_diyalog_acik()`). Yoksa kutu plazanın arkasında kalır.
   - Öne getirme (`_one_getir`) yalnız kullanıcı plazayı açıkça seçince çağrılır; veri turu ya da olay asla çağırmaz.
3. **Yalnız kullanıcı tıklamasıyla:** `oturum_ac`, `cevap_ac`, `oturum_ac_karttan` ve pano/yapıştırma yolları. Testte (`OFIS_TEST=1`) `shell_open`, Terminal, pano ve yardımcı hiç çağrılmaz; yalnız sayaç tutulur.
4. **Yazılar 2B katmanda** (`Yazi`, Nunito). 3B'de Label3D yoktur. Okunurluk: en az 11 px, kontrast ≥ 4,5. Kırmızı uyarı yoktur; bekleme dili kehribardır.
5. **Hafiflik:** boşta çizim yapılmaz (imza değişince çizilir). Animasyonlar ≤ 5 fps. Şerit ve bildirim modunda 3B sahneler serbest bırakılır.
6. **Kişisel veri koda girmez:** proje/şirket eşlemeleri `ayarlar_kisisel.json`'a ya da arayüzden kullanıcı dosyasına yazılır.

## 4. Çalıştırma
`$G` = Godot 4.7.2 çalıştırılabilir dosyası. Betikler `OFIS_GODOT` ortam değişkenini okur; ayarla:
`$env:OFIS_GODOT = "C:\...\Godot_v4.7.2-stable_win64_console.exe"`.
- İlk kurulum (font/ses içe aktarma): `$G --headless --path . --import`
- Aç: `$G --path .` (Godot editöründe F5 de olur)
- Ayrıştırma kontrolü: `$G --headless --path . --quit-after 60`. "SCRIPT ERROR" olmamalı. "Unexpected NUL character" uyarısı da olmamalı (v10.4: kaynak transcriptlerdeki araç çıktısında `\u0000` kaçışlarıydı; okuyucu bunları etkisizleştirir).

### Ortam değişkenleri (test ve önizleme)
| Değişken | Etki |
|---|---|
| `OFIS_TEST=1` | Test modu: pencere ekran dışına, odak almaz, dış eylem yok |
| `OFIS_ORNEK=1` | Gerçek veri yerine `tests/fixtures/ornek_model.json` |
| `OFIS_KISISEL=0` | `ayarlar_kisisel.json` yok sayılır (temiz makine gibi) |
| `OFIS_KOK=<klasör>` | `~/.claude/projects` yerine bu klasör |
| `OFIS_SAGLAYICILAR=claude,codex,opencode,antigravity` | Yalnız listelenen sağlayıcıları açar |
| `OFIS_CODEX_KOK`, `OFIS_OPENCODE_DB`, `OFIS_ANTIGRAVITY_METADATA` | Sağlayıcı veri yollarını geçersiz kılar |
| `OFIS_MOD=plaza\|serit\|bildirim` | Açılış modu |
| `OFIS_YOGUNLUK=sakin\|normal\|yogun\|haldir`, `OFIS_GECE=1` | Görsel önizleme |
| `OFIS_TAM_EKRAN=0`, `OFIS_GOREV_GIZLE=0` | Windows yardımcılarını kapatır |

## 5. Testler
**Test güvenliği (Windows):** pencereli testler kullanıcının ekranında açılmaz. Hepsi ayrı bir gizli masaüstünde koşar: `tools/gizli_masaustu.ps1`,
sarmalayıcısı `tools/kilitli_calistir.ps1` (aynı anda tek Godot). Süreçler yalnız kendi PID ağacıyla kapatılır, ada göre asla.
- Headless (her platform):
  - `$G --headless --path . --script res://tests/test_okuyucu.gd` (kişisel eşleme yoksa ilgili kontroller "ATLANDI" sayılır)
  - `res://tests/test_puantaj.gd`, `res://tests/test_yogunluk.gd`
  - `res://tests/test_codex_adaptor.gd`, `res://tests/test_opencode_adaptor.gd`, `res://tests/test_antigravity_adaptor.gd`, `res://tests/test_coklu_okuyucu.gd`
  - `res://tools/test_olaylar.gd`
  - `OFIS_TEST=1 OFIS_ORNEK=1` ile `res://tools/test_oyun_profili.gd`
- Ekran görüntüsü ve tıklama testleri (Windows, gizli masaüstü):
  - Komut: `.\tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_menu_duzenle.gd -Zaman 240`
  - Betikler alana göre adlandırılır: `tools/ekran_<alan>_<konu>.gd` (plaza, ofis, detay, serit, pano, bildirim, menu); tam K2 matrisi `tools/k2_matris.ps1`.
  - Çıktı `shots/` klasörüne gider; her betik "SONUC: N kontrol, 0 basarisiz" yazar.
- Odak/geçiş testi: `.\tools\gecis_testi.ps1 -Mod plaza|serit|bildirim -Senaryo tek|spam` → "ihlal=0".
- Cevap kutusu z-sırası: `powershell -File tools\pencere_bayraklari.ps1 -Betik res://tools/probe_cevap_ust.gd -Bekle 7`. "Claude'a cevap yaz", "Overtime"dan önce listelenmeli.
- macOS'ta `./test-headless.sh` ve `./build-macos.sh` kullanılabilir; `./baslat.command` çift tıklanabilir. Elle pencere listesi `TASARIM_MAC.md` §3'te.

## 6. Derleme
Export şablonlarını Godot'tan indir (Editor → Manage Export Templates).
- Windows (dağıtım, kişisel eşlemesiz): `$G --headless --path . --export-release "Windows Dagitim" build/Overtime/Overtime.exe`.
  Yanına üç yardımcıyı kopyala. Derleme: `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /out:gorev_gizle.exe gorev_gizle.cs`;
  `yapistir`, `tam_ekran` için aynısı.
- macOS (universal, ad-hoc imza): `$G --headless --path . --export-release "macOS" build/Overtime_mac/Overtime.zip`. Notarization yok.
- "Windows Desktop" preset'i geliştiricinin kişisel sürümüdür (`ayarlar_kisisel.json` gömülür). Dağıtıma "Windows Dagitim" kullan.

## 7. Veri modeli (kısa)
`Okuyucu.tara()` sözlük döner: `floors[]`. Her katta `key`, `name`, `grup`, `klasor`, `managers[]` bulunur.
Her müdürde `id`, `status` (working / delegating / waiting / idle / stale / away), `title`, `guncel_is`, `soru`, `recap`, `son_mesaj`, `plan`, `local_id`,
`bekleme_bas`, `baglam {token, pencere, oran, seviye}` ve `workers[]` bulunur. Ayrıntı ve sürüm notları: `VERI_SOZLESMESI.md`.
Kat adı sırası: kullanıcı elle adı → kişisel eşleme → proje kimliği (`project.godot` / `package.json` / `CLAUDE.md` başlığı) → klasör adı.

## 8. Katkı
Repo salt okunur bir vitrin olarak paylaşılıyor; değişiklikleri fork'unda yap. Yeni özellik eklerken §3'teki kurallara uy ve ilgili ekran görüntüsü testini güncelle.

## 9. Dil (v10)
Arayüz varsayılan İngilizce, Türkçe seçilebilir. Kaynak metinler Türkçe ve anahtar: `Dil.t("Seni bekliyor")`; çeviriler `i18n/en/*.json`, sözlük `i18n/SOZLUK.md`.
Ayrıntı (İngilizce): [DEVELOPER.md](DEVELOPER.md) §4. Yeni metin: `Dil.t()` ile sar, JSON'a ekle, `tools/dil_denetim.gd` koş.
