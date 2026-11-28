# Overtime macOS sürümü: yerel entegrasyon, doğrulama ve derleme

Durum: macOS üzerinde Godot 4.7.2 ile kaynaktan çalıştırma, headless testler, yerel C/Objective-C yardımcılar ve universal (`arm64 + x86_64`) `.app` exportu doğrulandı.

## 1. Yerel macOS bileşenleri (Windows yardımcılarının karşılıkları)

| Parça | Windows | macOS | Kaynak / Açıklama |
|---|---|---|---|
| Görev çubuğu / Dock + Pencere yönetimi | `gorev_gizle.exe` | `MacPencere` GDExtension (`addons/mac_pencere/mac_pencere.m`) | `dock_gizle` (`NSApplicationActivationPolicy`), şeffaf kenar/gölge temizleme (`pencere_temizle`), `masaustu_modu` (`kCGDesktopIconWindowLevel`), gizle/öne getir, Erişilebilirlik kontrolü (`AXIsProcessTrusted`) ve çentik (notch) Dinamik Ada paneli |
| Tam ekran oyun/film algılama | `tam_ekran.exe` | `tools/tam_ekran/tam_ekran.m` | Salt okunur `NSWorkspace` + `CGWindowList` tam ekran algılama ve `--oz-test` |
| Otomatik yapıştırma | `yapistir.exe` | `tools/yapistir/yapistir.m` | Erişilebilirlik izni varsa hedef Claude penceresine yalnız `Cmd+V` gönderir (**Enter asla basılmaz**) |
| Menü çubuğu simgesi | Sistem tepsisi (`StatusIndicator`) | Yerel menü çubuğu (`prefer_native_menu`) | `Dock'ta göster`, `Masaüstü widgetı (plaza)`, `Tam ekranda yalnız bildirim` seçenekleri |
| Küçültme / Çentik ada | `MODE_MINIMIZED` + sağ alt sıcak köşe | `_kucult()` + `MacPencere` Dinamik Ada | Çerçevesiz macOS penceresi simge durumuna küçültülmediği için gizlenir; bildirimler çentik/üst kenar adasında gösterilir |
| Geniş kök koruması | `C:` sürücü kökü | `$HOME`, `/`, `/tmp`, `/private/tmp` | `okuyucu.gd` içinde geniş kökler proje üstü sayılmaz |

Yardımcılar `./tools/mac_derle.sh` ile harici bağımlılık olmadan (yalnız Apple Clang + `AppKit`/`ApplicationServices`/`QuartzCore`/`CoreGraphics`/`Carbon`) universal `arm64 + x86_64` olarak derlenir; derlenmiş ikili dosyalar `.exe` ile aynı şekilde repoda tutulmaz (`.gitignore`).

## 2. Kaynaktan çalıştırma, test ve export

- `./baslat.command`: yerel yardımcılar eksikse `tools/mac_derle.sh` ile derler, Godot import'unu yapar ve projeyi başlatır.
- `./test-headless.sh`: çekirdek test paketini + `tests/test_ada_olay.gd` + dil denetimini çalıştırır.
- `./build-macos.sh`: `tools/mac_derle.sh` + Godot universal release export + dylib/helper kopyalama + ad-hoc `codesign` + doğrulama (`lipo`, `plutil`, `codesign --verify`).

Godot yolu otomatik bulunamazsa `OFIS_GODOT=/tam/yol/Godot ./baslat.command` kullanılabilir.

## 3. Bilinen notlar (Gatekeeper, TCC ve Retina)

1. **Gatekeeper:** Ad-hoc imzalı ve notarize edilmemiş paket ilk açılışta uyarabilir (`Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç` veya `xattr -dr com.apple.quarantine Overtime.app`).
2. **Erişilebilirlik (`yapistir`):** İzin verilmemişse uygulama yine çalışır; yanıt metni panoya kopyalanır ve kullanıcıya `Cmd+V` ipucu gösterilir (izin istemi zorlanmaz).
3. **TCC / Klasör izinleri:** `~/Documents`, `~/Desktop` veya `~/Downloads` altındaki projeler ve CSV dışa aktarımı ilk erişimde macOS dosya izni sorabilir.
4. **Retina (`allow_hidpi.macos=false`):** Masaüstü boyutu tutarlılığı korunur; 1× / 1,5× / 2× ölçek menüsü çalışır.
5. **Sağ alt sıcak köşe:** macOS'ta Dock / Sistem Hızlı Not çakışmasını önlemek için devre dışıdır (`GeriYol.etkin = false`); dönüş menü çubuğu simgesi veya çentik adasındandır.
