# v9.6 — Dağıtım sürümü + "Ofisini düzenle" (2026-11-26)

Amaç: arkadaşa verilen exe temiz açılsın, kendi projelerini doğru katlara koysun, yanlış olanı iki tıkla düzeltsin, ofisini kişiselleştirsin.

## Ayar katmanları (YÖNETİCİ yaptı — `scripts/ayar_kaynak.gd`)
1. `res://ayarlar.json` genel (katla_gun, baglam, gizli_klasorler, isimler.havuz/isci) — her exe'de.
2. `res://ayarlar_kisisel.json` geliştiricinin eşlemeleri — yalnız "Windows Desktop" exe'sinde; "Windows Dagitim" preset'i hariç tutar. `OFIS_KISISEL=0` yok sayar.
3. Kullanıcı: `AyarKaynak.kullanici_yolu` (= uygulamanın ayar dosyası; testte `user://ofis_ayarlar_test.json`).
- Yazma: `AyarKaynak.kullanici_yaz(anahtar, alt, deger)` (deger null = sil). `AyarKaynak.surum` artar; Okuyucu (bir sonraki `tara()`), `Logo`, `MaketTema`, `Yazi.sirket_renk` kendiliğinden tazelenir.
- Okuma: `AyarKaynak.sozluk(anahtar)` = katman birleşimi.

## Kullanıcı katmanı anahtarları (arayüz bunları yazar)
| Anahtar | Biçim | Etki |
|---|---|---|
| `kat_ad_elle` | {ilk ad: yeni ad} | Katın adı. Anahtar, katın elle adlandırılmadan önceki adı: mevcut ad bir değerse o anahtarı güncelle. Boş/aynı ad = kaydı sil (otomatiğe dön). Okuyucu otomatik adı ezer, `Isimler.tasi` müdür adlarını taşır. |
| `oturum_sirket` | {oturum kimliğinin ilk 8 karakteri: kat adı} | Oturumu o kata taşır (öncelikli eşleme). null = otomatik. |
| `gruplar` | {ana kat: [alt kat, …]} | TAM liste yazılır (birleşim `AyarKaynak.sozluk("gruplar")[ana]` + yeni). Alt kat `katla_gun` (7) gün sessizse ana kata katlanır. "Ayrı kat yap" = listeden çıkar. |
| `renkler` | {kat: 0–7} | `Yazi.SIRKET_PALET` sırası. |
| `logolar` | {kat: yol \| "rozet"} | Dosya yolu, ya da "rozet" (baş harf rozeti). null = otomatik (proje logosu). |
| `temalar` | {kat: tema} | `MaketTema.TEMALAR`'dan biri; null = otomatik. |
| `hosgeldin_goruldu` | bool | Hoş geldin kartı bir kez. |

Değişiklikten sonra: `app._tara()` hemen (yeni ad/kat), ofis sahnesi logo/maket/renk'i yeniden kurar.

## Arayüz
- **Plaza kat sağ tık:** "Kat adını değiştir…", "Şunun altına al ›" (diğer katlar), alt katsa "Ayrı kat yap", "Ofisini düzenle…".
- **Müdür sağ tık** (plaza/ofis/detay; mevcut "Adını değiştir…" yanına): "Başka kata taşı ›" (katlar + "Yeni kat…" + elle eşleme varsa "Otomatik (eşlemeyi kaldır)").
- **Ofis görünümü:** başlıkta küçük "✎ Düzenle" düğmesi -> Ofisini düzenle.
- **Ofisini düzenle paneli** (`scripts/ofis_duzenle.gd`, kâğıt kart, Puantaj panosu deseni, Kaydirici): Ad (+ Değiştir…), Renk (8 renk), Logo (Otomatik / Baş harf rozeti / Dosya seç… + 8-bit önizleme), Maket teması (Otomatik + 10 tema, ad + küçük simge), canlı önizleme; Geri: ←, Esc, sağ tık → Geri.
- **Hoş geldin kartı** (ilk açılış, plaza): "Her Claude Code projen bir kat · biri seni beklerse kehribar yanar · şerit/bildirimden dönüş: tepsi simgesi ya da sağ alt köşe · sağ tık = düzenle". [Tamam] [Nasıl okunur?] (lejant). İlk açılışta otomatik lejantın yerini alır.
- **Boş durum:** kat yoksa plaza ortasında "Henüz Claude Code oturumu yok — bir oturum açınca katın burada belirir." (klasör yoksa da aynı dost metin).

## Kurallar
- Metin giriş pencereleri mevcut "Adını değiştir…" penceresi gibi (odak alan küçük Window, Enter/Esc) — YALNIZ kullanıcı tıklamasıyla.
- Okunurluk ≥11 px, kontrast ≥4,5; yazılar 2B katmanda.
- `~/.claude` salt okunur; yalnız kullanıcı ayar dosyasına yazılır.
