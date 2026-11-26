# Overtime v8: Mesai Defteri + ofis yoğunluğu (uygulama planı)

*2026-11-25 · Yönetici kararı. Tasarım kaynağı: `TASARIM_V6_MESAI_DEFTERI.md` (tanımlar oradadır) + `TASARIM_V4.md` §1 (kariyer kartı).*

İki işçi turu, sırayla: **A: veri katmanı** (headless test edilir) → **B: arayüz** (gizli masaüstünde test edilir). Ardından test uzmanı `QA_KONTROL_LISTESI.md` ile doğrular. En sonda exe alınır.

## A. Veri katmanı

### A1. `scripts/puantaj.gd` (class_name Puantaj)
- **Kaynak:** `~/.claude/projects/**` altındaki ana `*.jsonl` dosyaları ve `subagents/*.jsonl` + `*.meta.json`. Salt okunur.
- **Ölçek:** ~200 dosya, ~2 GB. Çok büyük satırlar var (base64 görsel, tool_result).
  - Satır başına `JSON.parse_string` YOK. Yalnız kısa satırlar (< 32 KB) ve yalnız gerektiğinde parse edilir.
  - Uzun satırlar dize aramasıyla okunur: `"timestamp":"`, `"type":"user"|"assistant"`, `"stop_reason":"end_turn"`, `"type":"tool_use"` + `"name":"`, `"type":"tool_result"`, task-notification işaretleri. Bunlar için `rfind`/`find` kullanılır.
- **Artımlı çalışır.** Önbellek `user://puantaj/dosyalar.json` dosyasında tutulur: `{yol: {boyut, ofset, kısmi durum}}`. Sonraki taramalar yalnız yeni baytları okur. Dosya küçülürse sıfırdan okunur.
- **İlk tarama bir `Thread` içinde.** Ana döngüyü dondurmaz. `hazir` sinyali ve `ilerleme` (0–1) değeri verir. Sonraki artımlı taramalar 60 sn'de bir yapılır, büyük okuma yoksa ana iş parçacığında.
- **Günlük özet** `user://puantaj/YYYY-MM-DD.json` dosyasına yazılır. Yalnız sayılar ve şirket/çalışan adları tutulur, ham metin kopyalanmaz. Kaynak transcript silinse de geçmiş kalır: önbellekteki gün dosyası korunur ve ezilmez. Yalnız yeniden hesaplanan günler güncellenir.
- **Ölçüler.** Hepsi yerel saatle hesaplanır. Gece yarısını geçen aralıklar bölünür.
  - **sen_sn:** insan mesajı zaman damgaları bütün oturumlarda tek listede birleştirilir. Sayılmayanlar: tool_result, task-notification/peer, `<command-…>`/meta satırları. Ardışık iki mesaj arasındaki boşluk `esik` (varsayılan 600 sn, ayarlanabilir) altındaysa tamamı eklenir, değilse 120 sn eklenir. İlk mesaj da 120 sn sayılır. Sonuç aralık listesi olarak da tutulur (A1.sen_aralik), "sen yokken" hesabı bunu kullanır.
  - **ekip_sn:** her ana oturum turunun süresi ile her işçi dosyasının süresi toplanır.
    - Tur süresi: turun başlangıcı (insan ya da görev mesajı) ile `end_turn` asistan mesajı arasıdır. Tur bitmemişse son satıra kadar sayılır.
    - İşçi süresi: işçi dosyasındaki ilk ve son zaman damgası arasıdır.
    - Paralel çalışmalar toplanır, yani paralellik süreyi çarpar.
  - **overtime_sn:** `max(0, ekip − sen)`.
  - **yokken_sn:** ekip aralıklarının sen_aralik dışında kalan kısmı.
  - **gece_sn:** ekip süresinin 22:00–08:00 arasına düşen kısmı.
  - **Görev sayıları:** biten işçi (meta + dosya bitti), tamamlanan plan adımı (`update_plan` / `wrap_up` mantığı Okuyucu'daki gibi), kapanan tur.
  - **sirket_dagilim:** şirket başına ekip_sn ve görev. Şirket `Okuyucu.sirket_bul` ile, kat adı mantığı Okuyucu ile aynı. Aynı oturum her zaman aynı şirkete düşer.
  - **calisan:** çalışan adı başına sn, görev sayısı, araç çağrısı, araç adı sayımı (en sevdiği araç için) ve şirket sayımı. Ad `Isimler.isci_ad(tip)`, müdür adı `Isimler.mudur_temel(sirket)`. Müdürler için ayrıca işçiye verdiği iş sayısı ve biten plan adımı tutulur.
  - **yogunluk_egri:** gün içi 15 dk'lık 96 kova. Her kovada o aralıkta aynı anda çalışan (müdür turu + işçi) ortalaması tutulur. Buradan "en yoğun saat" çıkar.
  - **rekor_eszaman:** günün en yüksek eşzamanlı çalışma sayısı.
- **API:**
  - `gun(tarih) -> Dictionary`
  - `aralik(bas, bit) -> Dictionary`: toplamlar + günlük liste
  - `bugun() / hafta() / ay()`
  - `son7() -> Array`: her gün için `{tarih, sen_sn, ekip_sn}`
  - `ayin_calisani(ay) -> {ad, gorev, sn}`
  - `kariyer(ad) -> Dictionary`: toplam/hafta/bugün görev, toplam sn, ortalama görev sn, araç çağrısı, en çok çalıştığı 3 şirket, son 5 görev `{baslik(desc), sn, sirket}`, en sevdiği araç + unvanı ("Bash ustası" vb., araç → unvan tablosu)
  - `csv_kaydet(yol) -> bool`: günlük satırlar
- **Ayarlar** (`user://ofis_ayarlar.json`): `puantaj_esik_sn` (600) ve `gun_sonu_bildirim` (true).

### A2. `scripts/yogunluk.gd` (class_name Yogunluk)
- Her tara() sonucuyla `besle(veri, simdi_sn)` çağrılır.
- Ham puan şirket başına ve bütün plaza için ayrı hesaplanır:
  - etkin (working) müdür × 15
  - çalışan işçi × 10
  - dakikadaki araç çağrısı × 2. Hesap: `tool_count` farkları, son 120 sn penceresi. Müdür araç sayısı okuyucuda yoksa eklenir; `arac_say` kuyruktan sayılır.
  - waiting × 5
- 0–100 aralığına kırpılır. Yumuşatma üstel yapılır (τ ≈ 10 sn, ~30 sn'de oturur).
- `seviye(puan)`: `sakin` (<10), `normal` (<40), `yogun` (<75), `haldir` (≥75).
- `eszaman()`: anlık çalışan müdür + işçi sayısı. Gün rekoru tutulur. Rekor şu üç koşulla `rekor` olayı üretir:
  - uygulama ≥ 120 sn açık,
  - eşzamanlı sayı ≥ 3,
  - önceki rekor geçildi.
- `gece()`: 22:00–08:00 arası ve puan > 10.

### A3. Olaylar
- **`gun_sonu`:** günde bir kez. İki durumda tetiklenir:
  - (a) 23:00'ten sonra o gün ekip_sn ≥ 30 dk ise,
  - (b) ekip_sn ≥ 30 dk iken 90 dk hiç etkinlik yoksa ve saat ≥ 18:00 ise.
  
  Metin: "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max". Bildirim türü ayarı `gun_sonu` (varsayılan açık). Gün `user://puantaj/` içinde "bildirildi" diye işaretlenir.
- **`rekor`:** bildirim türü varsayılan KAPALI. Konfeti her durumda gösterilir (UI'da). Ses yok.
- Mevcut a–h senaryoları aynen geçmeli.

### A4. Testler (headless)
- `tests/test_puantaj.gd`. Kullanılacak fikstürler `tests/fixtures/puantaj/`: küçük sahte proje ağacı, 2 ana oturum + 3 işçi, gece yarısını geçen tur, uzun satır, task-notification.
  Elle hesaplanmış beklenen değerlerle şunlar doğrulanır:
  - sen_sn, ekip_sn, yokken, gece, görev sayıları, şirket dağılımı, kariyer, CSV
  - artımlı okuma (dosyaya satır ekle, yalnız fark okunur)
- `tests/test_yogunluk.gd`: seviye eşikleri, yumuşatma ve rekor.
- `tools/puantaj_gercek.gd`: gerçek veriyle ilk tarama süresini ve bellek kullanımını ölçer. Bugün/hafta özetini yazdırır.
  - Hedef: ilk tarama < 60 sn (thread), artımlı tarama < 200 ms.
  - Fizibilite rakamlarıyla (sen ~1,8 sa, ekip ~13,9 sa, 2026-11-25 03:30'a kadar) aynı mertebede olmalı.

## B. Arayüz
1. **Puantaj panosu** (`scripts/puantaj_pano.gd`; yeni görünüm `puantaj`, detay gibi kâğıt kart, `Kaydirici` ile kayar).
   - **Açılış yolları:**
     - plaza etiketli düğmeler: Şerit · Bildirim · **Puantaj** · Sabitle
     - plaza sağ tık menüsü
     - tepsi menüsü
     - lobide "Puantaj" tabelasına tık
   - **Geri dönüş yolları:** ← düğmesi, Esc, sağ tık → Geri.
   - **İçerik:**
     - üstte sekmeler: Bugün · Bu hafta · Bu ay
     - büyük satır: "Ekip bugün ≈13,9 sa mesai yaptı"
     - "Sen ≈1,8 sa · overtime ≈12,1 sa · sen yokken ≈… · gece ≈…"
     - görevler (işçi / adım / tur)
     - 7 günlük çubuk grafik (sen ve ekip, iki renk, lejantlı)
     - şirket dağılımı çubukları (`Yazi.sirket_renk`)
     - çalışan sıralaması (ad · rol · sa · görev)
     - "Ayın çalışanı" çerçeveli portre (sprite yüzü)
     - bugünkü yoğunluk sparkline'ı + "en yoğun saat: 02:00–03:00"
     - "CSV olarak kaydet" düğmesi: dialog AÇMAZ, `Belgeler/Overtime/puantaj_YYYY-MM-DD.csv` dosyasına yazar ve yolu plakada gösterir
   - Bütün süreler "≈" ile yazılır. İlk tarama sürerken "Puantaj hesaplanıyor… %NN" gösterilir.
2. **Kariyer kartı.** Detayda bir işçi satırına tıklayınca (ya da sağ tık → "Kariyer") kâğıt kart açılır. İçerik TASARIM_V4 §1'deki gibidir. Müdür için detay başlığında "Kariyer" bağlantısı olur. Geri dönüş: Esc ya da ←.
3. **Yoğunluk görselleri.** Süs animasyonları ≤ 5 fps. Şerit ve bildirim modunda 3B yok.
   - **Plaza:**
     - sakin: pencereler loş, çatıda kuş
     - normal: çalışan katların ışığı yanık (mevcut davranış)
     - yoğun: katlardan piksel "tık" parçacıkları
     - haldır huldur: binanın yanında yanıp sönen "BUSY!" neonu + hızlı yanıp sönen çatı anteni
     - gece: masa lambaları ve "z"
     - lobide küçük "Ayın çalışanı" plakası (2B yazı katmanı)
   - **Ofis içi:**
     - sakin: herkes kanepede/kahvede yavaş nefes alır
     - yoğun: yazma animasyonu ×1,6, masada kupa birikir
     - haldır huldur: Pip (tarayıcı) masalar arasında koşar, müdür ayakta durur
     - gece: lamba yanar, "z" çıkar
   - **Şerit:**
     - sakin satır: "☕ Ofis sakin · bugün ekip ≈13,9 sa mesai yaptı"
     - yoğun: şirket rengi bloğu nabız atar (2 sn)
     - haldır huldur: 🔥 simgesi + "haldır huldur: 5 iş aynı anda"
   - **Rekor anı:** plazada ya da şeritte 2 sn konfeti, ses yok.
4. **Ayarlar menüsü.** Bildirim türlerine "Gün sonu özeti" (açık) ve "Rekor" (kapalı) eklenir. "Mesai eşiği: 5 / 10 / 15 dk" seçeneği eklenir.
5. **Lejant.** Yoğunluk seviyeleri ve Puantaj satırı eklenir.
6. **Test.** `tools/ekran_goruntusu_v8.gd` gizli masaüstünde hem `-Ornek 1` hem `-Ornek 0` ile çalışır. Görüntüler `shots/v8_*.png` olarak çıkar.
   Fikstüre `puantaj` örnek verisi ve `yogunluk` zorlaması eklenir (`OFIS_YOGUNLUK=sakin|normal|yogun|haldir`, `OFIS_GECE=1`).
   Kontrol edilenler:
   - pano açma ve kapama yolları
   - sekmeler
   - CSV
   - kariyer kartı
   - dört yoğunluk seviyesinin plaza/ofis/şerit görüntüsü
   - konfeti
   - okunurluk (`qa_olcum_v3`)
   - v7/v6/v4 testleri hâlâ geçiyor

## Kabul
- A: `test_puantaj`, `test_yogunluk`, `test_olaylar`, `test_okuyucu` TAMAM. Gerçek ilk tarama < 60 sn, ana döngü donmaz.
- B: v8 görsel testi TAMAM, eski görsel testler TAMAM. QA_KONTROL_LISTESI'nin her maddesi cevaplanmış olmalı.
- CPU ve RAM her modda v7'den en çok %20 kötü.
- Exe: `build/Overtime/Overtime.exe`. Kilitliyse `Overtime_v8.exe`.

## A sonucu: API

*A tamamlandı (2026-11-25). Testler: `tests/test_puantaj.gd`, `tests/test_yogunluk.gd`, `tools/test_olaylar.gd`, `tests/test_okuyucu.gd` hepsi TAMAM. Gerçek veri ölçümü: `tools/puantaj_gercek.gd`. Sınıf önbelleği için yeni `class_name` sonrası bir kez `godot --headless --path . --import` gerekir.*

### Uygulamadaki bağlantı (`uygulama.gd`, gösterim yok)
- `app.puantaj: Puantaj` (null olabilir: `OFIS_PUANTAJ=0` ya da test modunda `OFIS_PUANTAJ` verilmediyse), `app.yogunluk: Yogunluk` (her zaman var), `app.v8_olaylar: Array` (en çok 20; B tüketir ve temizler).
- `_ready`: `puantaj.baslat()` (ilk tarama thread). `_tara()` (2 sn) → `puantaj.isle()`. `veri_ver(d)` → `yogunluk.besle(d, Time.get_ticks_msec()/1000.0)` + `Olaylar.gun_sonu_kontrol(puantaj, d)`; çıkan `rekor` ve `gun_sonu` olayları `v8_olaylar`'a eklenir. Bildirim kartına YÖNLENDİRİLMEZ (kart.gd bu türleri bilmiyor; B yapacak).
- `app.bildir` sözlüğüne `gun_sonu: true`, `rekor: false` eklendi (menü B'de). Ayar dosyası alanları: `puantaj_esik_sn` (600, 130–3600), `gun_sonu_bildirim` (true).

### Puantaj (`scripts/puantaj.gd`)
Oluştur: `Puantaj.new(kok := "", veri_dizini := "user://puantaj", ayar_yolu := "user://ofis_ayarlar.json")`. Alanlar: `hazir_mi: bool`, `ilerleme: float` (0–1, ilk tarama), `gun_sonu_acik`, `esik_sn`, `tz_sn`, sinyal `hazir`. Tarih anahtarı her yerde `"YYYY-MM-DD"` (yerel gün).
- `baslat()` ilk taramayı thread'de başlatır; `isle() -> bool` ana döngüden çağrılır (60 sn'de bir artımlı tarama, büyük okuma thread'e gider; yeni veri olduysa true). `tara_senkron()`, `kaydet()`, `kapat()`.
- `gun(tarih) -> Dictionary`, `bugun()`, `hafta()` (Pzt–bugün), `ay()` (1.–bugün), `aralik(bas, bit)`. Veri yoksa sıfırlı iskelet. Alanlar: `tarih, sen_sn, ekip_sn, overtime_sn, yokken_sn, gece_sn, mesaj` (insan mesajı sayısı), `gorev{isci, adim, tur}`, `gorev_toplam` (= isci + adim), `sirket_dagilim{şirket:{ekip_sn, gorev}}`, `calisan{ad:{tur "mudur"|"isci", sn, gorev, arac, araclar{araç:n}, sirketler{şirket:sn}, verilen_is, adim}}`, `yogunluk_egri` (96 değer, 15 dk kova, ortalama eşzamanlı), `rekor_eszaman`, `en_yogun_saat` ("02:00–03:00" ya da ""), ayrıca sıralı listeler `calisan_sira[]` (sn'ye göre azalan, her öğe `calisan` alanları + `ad`) ve `sirket_sira[]` (`{sirket, ekip_sn, gorev}`). `aralik/hafta/ay` ek olarak `bas, bit` ve `gunler[]` (`{tarih, sen_sn, ekip_sn, overtime_sn, yokken_sn, gece_sn, gorev_toplam, rekor_eszaman, en_yogun_saat}`, boş günler dahil); `overtime_sn = max(0, toplam ekip − toplam sen)`; `yogunluk_egri` veri olan günlerin ortalaması.
- `son7() -> [{tarih, sen_sn, ekip_sn}]` (eskiden yeniye, bugün dahil).
- `ayin_calisani(ay := "YYYY-MM") -> {ad, gorev, sn}` (yalnız işçiler, en çok süre; yoksa `{}`).
- `kariyer(ad) -> {ad, tur, bulundu, gorev{toplam, hafta, bugun}, sn_toplam, ort_gorev_sn, arac_cagrisi, sirketler[{sirket, sn}] (ilk 3), son_gorevler[{baslik, sn, sirket}] (son 5; işçide biten görevler, müdürde şirketinin işçileri), sevdigi_arac, unvan ("Bash ustası" vb.), araclar{}}`.
- `csv_kaydet(yol) -> bool` (dizini kendisi açar; başlık + günlük satır, saatler 2 ondalık). `bildirildi_mi(tarih)`, `bildirildi_isaretle(tarih)`, `gunler_listesi()`, `Puantaj.en_yogun_saat(egri)`, `Puantaj.arac_unvani(ad)`.
- Süre biçimi B'de "≈" ile: örn. `Olaylar.saat_metni(sn)` → `"13,9"`.

### Yogunluk (`scripts/yogunluk.gd`)
- `besle(veri, simdi_sn) -> Array` (rekor olayları `{tur:"rekor", sayi, zaman, metin}`); `puan_plaza() -> float`, `puan(sirket) -> float`, `seviye_plaza()`, `seviye_sirket(s)`, `static seviye(puan) -> "sakin"|"normal"|"yogun"|"haldir"`, `eszaman() -> int`, `gun_rekoru()`, `rekor_ata(n, gun)`, `gece() -> bool`, `ozet() -> {plaza, seviye, eszaman, gece, rekor, mudur, isci, bekleyen, arac_dk}`, `sirketler()`.
- `Okuyucu` müdür sözlüğüne `arac_say` ve `arac_ts` (son ≤80 araç çağrısının unix zamanı) alanları eklendi.

### Olaylar (`scripts/olaylar.gd`)
- `TURLER` artık `gun_sonu`, `rekor` da içerir. `Olaylar.gun_sonu_kontrol(puantaj, veri) -> Array` (günde bir kez, bildirildi işaretler; olay `{tur:"gun_sonu", tarih, kosul "a"|"b", sen_sn, ekip_sn, gorev, metin, zaman}`), saf yardımcılar `gun_sonu_karar`, `gun_sonu_metni`, `gun_sonu_olayi`, `son_etkinlik`.

### A düzeltmeleri (2026-11-25, ikinci tur)
- **Aktif süre:** işçi ve müdür-tur süresi artık ilk–son damga arası değil, ardışık damgalar arası boşlukların toplamıdır: boşluk < `puantaj_esik_sn` (600) ise eklenir, değilse 0. tool_use ile tool_result arasındaki boşluk (uzun komut) en çok 60 dk sayılır (daha uzunsa 60 dk eklenir, sonrası 0). Kayıtlar eşik değerini taşır; eşik değişirse dosyalar sıfırdan okunur. `Puantaj.aktif_sn(kayit)`, kariyer süreleri de aktif süredir.
- **Ad yazma yok:** Puantaj `Isimler.mudur_temel` kullanmaz; `Puantaj.mudur_adi_oku(sirket)` yazmayan sorgudur (kayıtlı ad, yoksa "<Şirket> müdürü"; kaydedilmez). Test: `tests/test_puantaj.gd` ayar dosyasının baytlarını ve `Isimler.havuz_atama`'yı taramadan önce/sonra karşılaştırır.
