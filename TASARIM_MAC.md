# Overtime macOS sürümü (v9.7): denetim, riskler, deneme listesi

Durum (2026-11-27): macOS 26.5.2 / Apple M1 Pro üzerinde Godot 4.7.2 ile kaynak çalıştırma, headless testler ve universal `.app` exportu doğrulandı.
Windows'tan export edilen önceki v9.7 paketi gerçek Mac'te denenmemişti; bu forkta yerel Mac exportu kullanılıyor. Aşağıdaki liste ilk Mac kullanıcısı için.

## 1. Kod denetimi: Windows'a özgü yollar

| Parça | Windows | macOS'ta ne oluyor | Değişiklik |
|---|---|---|---|
| Transcript kökü | `%USERPROFILE%/.claude/projects` | `$HOME/.claude/projects` | `PlatformYol.ev()` (`okuyucu.gd _init`) |
| Claude-Data (`local_id`, "Oturumu aç") | `%LOCALAPPDATA%/Claude-Data/claude_<profil>/claude-code-sessions/<hesap>/<org>/local_*.json` | `~/Library/Application Support/Claude/claude-code-sessions/<hesap>/<org>/local_*.json` (topluluk kaynaklı; resmî belge yok) | `PlatformYol.claude_data_kok()`; `local_tara` artık hem `kök/claude-code-sessions` hem `kök/*/claude-code-sessions` tarar |
| Transcript klasör adı | `C--Users-pc-oyun-ofis` | `-Users-ad-proje` | Değişiklik gerekmedi: eşleme sonek/`cwd` ile; `ProjeKimlik` `/` ile başlayan yolu zaten mutlak sayıyor |
| Geçici klasör (test, logo test önbelleği, CSV testi) | `%TEMP%` | `$TMPDIR`, yoksa `/tmp` | `PlatformYol.gecici()` |
| CSV | `OS.SYSTEM_DIR_DOCUMENTS/Overtime` | `~/Documents/Overtime` (ilk yazışta macOS "Belgeler klasörüne erişim" izni sorabilir) | Değişiklik yok |
| `yapistir.exe` (otomatik Ctrl+V) | var | **yok**: yalnız pano + `claude://` bağlantısı; ipucu "Cmd+V" der | `OS.get_name()` koruması zaten vardı; ipucu `PlatformYol.kisayol("V")` |
| Cevap kutusu gönder | Ctrl+Enter | Cmd+Enter da çalışır (Ctrl+Enter de) | `meta_pressed` eklendi, etiket platforma göre |
| `gorev_gizle.exe` (görev çubuğu/alt-tab) | var | yok; Info.plist `LSUIElement=true` eklendi (**bkz. Risk 1**) | menüde "Görev çubuğunda göster" macOS'ta gizli |
| `tam_ekran.exe` (oyun/film profili) | var | yok; profil sessizce kapalı (`OS.get_name()` koruması). İleride NSWorkspace eşdeğeri, gerekmeyebilir (Risk 3) | menüde "Tam ekranda yalnız bildirim" macOS'ta gizli |
| Tepsi (`StatusIndicator`) | sistem tepsisi | menü çubuğu simgesi (Godot destekliyor) | değişiklik yok |
| Şeffaf + şekilli pencere (`window_set_mouse_passthrough`) | var | Godot macOS'ta destekliyor | değişiklik yok |
| Hep üstte | `HWND_TOPMOST` | `NSFloatingWindowLevel` | değişiklik yok |
| Odak (v9.6.1 kuralı) | Godot bayrak değişiminde pencereyi etkinleştiriyordu | macOS'ta `setLevel` etkinleştirmez; NO_FOCUS = pencere key olamaz | değişiklik yok (Windows kuralı zararsız) |
| Retina | DPI farkında | Godot hiDPI açıkken boyutlar piksel: 420×660 pencere yarım boyda görünürdü | `display/window/dpi/allow_hidpi.macos=false` (yalnız macOS; çizim 1x ve macOS büyütür, yazı biraz yumuşak) |
| Ekran dışı gizleme (-32000) | çalışır | kenarlıksız pencere ekran dışına konabilir (varsayım) | deneme listesi |
| `claude://code/continue?session=…` | çalışır | Claude masaüstü macOS'ta aynı şemayı kaydediyorsa çalışır | deneme listesi |

Yeni dosya: `scripts/platform_yol.gd` (`PlatformYol`: `mac()`, `ev()`, `gecici()`, `claude_data_kok()`, `kisayol()`, test kancası `sahte_os`).
Windows'ta her fonksiyon eski değeri döndürür.

## 2. Riskler ("alt-tab gibi bizi bozacak bir şey olur mu?")

1. **Dock ve Cmd+Tab'da görünme (büyük olasılıkla görünecek).** Godot 4 macOS'ta açılışta etkinleştirme politikasını her zaman
   "Regular" yapıyor; ikili dosyada `LSUIElement` okuması yok. Yani Info.plist'teki `LSUIElement` büyük olasılıkla ezilir:
   Overtime Dock'ta bir simge ve Cmd+Tab'da bir giriş olarak görünür. Bu **odak çalmaz**, yalnız fazladan bir giriş olur.
   Gerçek çözüm küçük bir GDExtension (`[NSApp setActivationPolicy:Accessory]`), ancak Mac'te derlenmesi gerekir. Deneme 3 sonucu belirler.
2. **Açılışta odak.** Bir macOS uygulaması açılınca öne gelir (Windows'ta da ilk açılış böyle). Sonrasında veri turu, olay, kart
   bayrak değişimi odak almaz (Windows'taki SetWindowPos sorunu macOS'ta yok). Deneme 5.
3. **Tam ekran Space'ler (güvenli taraf).** Godot pencereleri `fullScreenAuxiliary` / `canJoinAllSpaces` istemez. Sonuç:
   tam ekran oyun/film kendi Space'inde açıkken plaza, şerit ve bildirim kartları **üstüne çıkmaz** (oyun bozulmaz), ancak görünmez de.
   Ses yine çalar. Yani Windows'taki oyun profilinin işini macOS kendiliğinden yapıyor. Kartın kullanıcıyı Space'ten çekmediği doğrulanmalı (Deneme 7).
4. **Tek masaüstünde kalma.** Aynı sebeple Overtime yalnız açıldığı masaüstünde (Space) görünür; başka masaüstüne geçince yok olur.
   Çözüm (Dock simgesine sağ tık → Seçenekler → "Tüm Masaüstleri") yalnız Dock simgesi varsa mümkün.
5. **Gatekeeper.** Ad-hoc imzalı ve notarize edilmemiş: ilk açılışta "geliştirici doğrulanamadı" uyarısı çıkar. macOS 15+ için
   "sağ tık → Aç" yetmez: Sistem Ayarları → Gizlilik ve Güvenlik → "Yine de Aç". Kısa yol: `xattr -dr com.apple.quarantine`.
   Notarization için Apple Developer Program gerekir (99 USD/yıl), Windows'tan `rcodesign` ile yapılabilir.
6. **İzin pencereleri (TCC).** Proje klasörleri `~/Documents`, `~/Desktop` ya da `~/Downloads` içindeyse proje adı ve logo okunurken
   macOS "Overtime, Belgeler klasörünüzdeki dosyalara erişmek istiyor" diye sorabilir. Reddedilirse yalnız otomatik ad ve logo düşer
   (katlar `.claude/projects` kaydından yine oluşur). CSV dışa aktarmada da aynı izin istenir.
7. **Sağ tık.** Menülerin çoğu sağ tıkla açılır. İki parmak dokunuşu çalışır; Ctrl+tık Godot'ta sol tık + Ctrl olarak gelir, menü açmayabilir.
8. **Retina.** hiDPI kapalı: yazılar Windows'taki kadar keskin olmayabilir. Boyut menüsü (1x/1,5x/2x) çalışır.
9. **OpenGL/ANGLE ve şeffaflık.** gl_compatibility macOS'ta OpenGL ya da ANGLE (Metal) üzerinden çalışır. Şeffaf arka planın siyah
   görünmesi olası tek görsel risk (Deneme 2).
10. **Sıcak köşe.** Dönüş hapı ekranın kullanılabilir alanının sağ alt köşesinde. Dock gizliyse macOS'un kendi sağ alt sıcak köşesi
   (varsayılan: Hızlı Not) da aynı anda tetiklenebilir. Menü çubuğu simgesi her zaman yedek dönüş yolu.

## 3. Mac deneme listesi (kullanıcı ya da arkadaş, ~20 dk)

Hazırlık: Claude masaüstü uygulamasında en az bir Claude Code oturumu açık olsun. Etkinlik Monitörü'nü açık tut.

1. **Kurulum.** Zip'i çift tıkla aç, `Overtime.app`'i Uygulamalar'a sürükle. Aç. Uyarı çıkarsa: Sistem Ayarları → Gizlilik ve Güvenlik →
   "Yine de Aç" (ya da Terminal: `xattr -dr com.apple.quarantine /Applications/Overtime.app`). *Not al:* hangi uyarı çıktı, kaç adım sürdü.
2. **İlk görünüm.** Sağ altta şeffaf bir bina adası çıkmalı (arka planı siyah kutu değil). Boyutu Windows'taki gibi mi (ekranın ~yarı
   yüksekliği değil, ~660 nokta)? Ekran görüntüsü al (Cmd+Shift+4).
3. **Dock / Cmd+Tab.** Dock'ta Overtime simgesi var mı? Cmd+Tab listesinde var mı? (Risk 1, beklenen: büyük olasılıkla var.)
4. **Katlar.** Katlar proje adlarınla mı? Bekleyen oturum kehribar mı? Bir kata tıkla → ofis; bir müdüre tıkla → detay; "Claude'un son mesajı" dolu mu?
5. **Odak.** Bir metin düzenleyicide yazarken 2 dk bekle (Claude bir iş bitirsin): yazdığın yer odağı kaybetmemeli. Bildirim kartı çıktıysa
   tıklamak, altındaki uygulamaya geçmeli (kart tıklama geçirir).
6. **Tıklama geçirme.** Binanın dışındaki şeffaf alana tıkla: alttaki pencere tıklanmalı. Binaya tıklayınca Overtime tıklanmalı.
7. **Tam ekran.** Bir videoyu ya da oyunu tam ekran aç (yeşil düğme). Claude bir iş bitirsin: oyun/video bozulmamalı, masaüstüne
   atılmamalısın. Ses duyulabilir. Çıkınca Overtime yerinde mi?
8. **Hep üstte.** Plaza düğmesi "Sabitle" açıkken başka bir pencereyi üstüne sürükle: Overtime üstte kalmalı. Kapatınca altta kalmalı.
9. **Modlar.** Şerit modu (ince hap ekranın üstünde, menü çubuğunun altında mı?), Yalnız bildirim. Menü çubuğundaki Overtime simgesinden plazaya dön.
10. **Sağ tık.** Kata iki parmakla tıkla → menü açılmalı. Ctrl+tık da dene, sonucu not et.
11. **Cevap yaz.** Bekleyen müdür detayı → "Claude'a cevap yaz…" → yaz → Cmd+Enter. Claude uygulaması o oturumla açılmalı, metin panoda
    olmalı (Cmd+V ile yapıştır; Overtime Mac'te kendisi yapıştırmaz). "Oturumu aç" da dene.
12. **Puantaj CSV.** Puantaj → CSV. İzin sorulursa ver; `~/Documents/Overtime/` içinde dosya olmalı.
13. **Masaüstleri.** Mission Control'de ikinci masaüstüne geç: Overtime orada görünmez (Risk 4, beklenen). Not et.
14. **CPU/RAM.** Etkinlik Monitörü'nde Overtime: 5 dk boşta CPU (hedef < %5), Bellek (Windows'ta ~180 MB). Apple Silicon mı Intel mi, yaz.
15. **Kapatma.** Menü çubuğu simgesi → Çıkış. Süreç kaybolmalı.

Sonuçları şu biçimde geri yolla: `madde no · tamam/sorun · not` + ekran görüntüleri. Sorunlu maddeler için bkz. Riskler.

## 4. Kaynaktan çalıştırma ve doğrulama

- `./baslat.command`: Godot'u bulur, ilk açılışta import eder ve projeyi çalıştırır.
- `./test-headless.sh`: platformdan bağımsız test paketini çalıştırır.
- `./build-macos.sh`: universal release export eder, imzayı ve mimariyi doğrular.

Godot yolu otomatik bulunamazsa `OFIS_GODOT=/tam/yol/Godot ./baslat.command` kullan.

## 5. Export

- Preset "macOS" (`export_presets.cfg` preset.2): dağıtım filtreleri (kişisel `ayarlar_kisisel.json`, `tests/*` hariç), universal,
  `codesign/codesign=1` (Godot yerleşik ad-hoc; Windows'ta çalışır), notarization kapalı, `application/additional_plist_content` = LSUIElement,
  `display/high_res=false`, bundle id `app.overtime.plaza`, simge `brand/simge_256.png` → icns.
- Proje ayarı `rendering/textures/vram_compression/import_etc2_astc=true` (universal/arm64 için zorunlu; Windows exe'ye etkisi yok).
- Komut: `$G --headless --path . --export-release "macOS" build/Overtime_mac_vX/Overtime.zip` → `Overtime.app.zip` olarak yeniden adlandır,
  yanına `build/BENIOKU_mac.txt` kopyala. Doğrula: `unzip -l` (7 dosya, `_CodeSignature/CodeResources`), `zipinfo` (MacOS/Overtime `-rwxr-xr-x`),
  `grep -c -a market-suite` pck = 0.
- Windows'tan yapılamayanlar: `.dmg`, Apple kimliğiyle imza (rcodesign + sertifika ile yapılabilir), notarization (Apple hesabı).
