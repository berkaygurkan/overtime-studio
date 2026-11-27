# Ofis v4 — "Her yerde yanında" (tasarımcı tarifi)

*2026-11-25 · Girdi: kullanıcının v3 geri bildirimi · Durum: **taslak, kullanıcı onayı bekliyor***

## Kullanıcı ne dedi → altta yatan sorun → karar
| Gözlem | Altta yatan sorun | Karar |
|---|---|---|
| "Çalışanların toplam kaç task yaptığını görelim" | Kişiler anlık durumdan ibaret; geçmişleri yok, bağ kurulmuyor | **Çalışan kariyer kartı** + "Ayın çalışanı" (§1) |
| Claude kenar çubuğu karışık: "atlas diye açmışım, içinde başka iş yapıyor; klasör adının anlamı yok" | Klasör = proje varsayımı yanlış. Kullanıcı klasörü rastgele seçiyor, iş başka | **Şirketler işten çıkarılır**, klasörden değil (§2) |
| "Oyun oynarken 'bitti' bildirimi gelmiyor" | Claude bildirimi tam ekran oyunda görünmüyor | **Bildirim modu** (§3) |
| "Çoğunlukla masaüstünde değilim" / ETS2 ekran görüntüsü: üstte boşluk var | Plaza yalnız masaüstünde işe yarıyor, kullanıcı çoğu zaman tam ekranda | **Şerit modu**: tek satırlık, ekranın üstünde (§3) |
| "Plaza dikey, ofis yatay olabilir" | Tek pencere boyutu her görünüme uymuyor | Görünüm başına pencere biçimi (§4) |
| "Godot arkada açılıp oyunumu alt-tab yapıyor, ölüyorum" | Test pencereleri odağı çalıyordu | **Düzeltildi (doğrulama bekliyor)** (§6) |
| "Masaüstü uygulaması küçük olmalı, sistemi yormamalı; exe olmalı" | Godot ile 200 MB / %3–5 tek çekirdek; Godot editörüyle açılıyor | **Exe** + hafif modlar 3B'yi tamamen kapatır (§5) |

## 1. Çalışan kariyer kartı
- Her işçi tipi (asset-ustasi, uygulayici, test-kosucu, tarayici, kidemli, serbest araştırmacı) **kalıcı bir çalışan**. Aynı yüz, aynı ad (tohumla: "Selin — Kıdemli Uygulama Uzmanı").
- Kişiye tıklayınca detayda **Kariyer** sekmesi:
  - Toplam görev, bu hafta, bugün. Toplam çalışma süresi, ortalama görev süresi. Toplam araç çağrısı.
  - En çok çalıştığı şirketler (çubuk). Son 5 görev (başlık + süre + şirket).
  - En sevdiği araç (en çok kullandığı: "Bash ustası", "Blender'cı").
- Plazanın lobisinde **"Ayın çalışanı" panosu**: bu ayın en çok görev bitiren çalışanı, çerçeveli portre.
- Müdürler (ana oturumlar) için de: kaç işçiye iş verdi, kaç adımlık plan bitirdi.
- Veri: bütün `subagents/*.meta.json` dosyaları (tüm zamanlar), ilk açılışta bir kez taranır, sonra yalnız yeni dosyalar eklenir. Sonuç `user://kariyer.json` önbelleğine yazılır.

## 2. Şirketler işten çıkarılır, klasörden değil
- Her oturuma bir **"proje kimliği"** atanır. Sıra:
  1. kullanıcı kuralı
  2. başlıktaki anahtar kelime
  3. çalışma klasörü (cwd)
  4. "Yeni gelenler"
- Anahtar kelimeler `ayarlar.json` → `sirketler`:
  `{"Fluff Frenzy": ["fluff", "pelus", "pofi", "patch", "tess"], "MarketSuite": ["marketsuite", "market-suite", "logo"], "Uğrak": ["uğrak", "ugrak", "randevu"], "Gezirota": ["gezirota", "turizm"]}`.
  Başlıkta ve son isteklerde geçen kelimelere bakılır, klasör adı yalnız ipucu.
- Eşleşmeyen oturum **lobideki "Yeni gelenler" bekleme koltuğuna** oturur. Kullanıcı kişiye sağ tıklar → "Şirkete taşı ▸ Fluff Frenzy / Yeni şirket kur…". Seçim kural olarak kaydedilir ve bir daha sorulmaz.
- Bir oturumun başlattığı yan oturumlar (Claude uygulamasındaki iç içe ağaç) **aynı şirketin bir bölümü**: aynı katta, kendi küçük odasında.
- Şirket adı ve rengi kullanıcı tarafından değiştirilebilir (sağ tık → Şirketi düzenle).
- Böylece plaza, kenar çubuğundaki dağınıklığı **işe göre** düzenlenmiş halde gösterir. Bu uygulamanın asıl faydası bu.

## 3. Üç mod (tepsi ikonundan seçilir)
Windows sistem tepsisinde Ofis simgesi olur (Godot `StatusIndicator`). Sağ tık menüsü: Plaza · Şerit · Yalnız bildirim · Gizle · Hep üstte · Çıkış.
Mod değiştirmek için uygulamaya odaklanmak gerekmez; oyun bölünmez.

### a) Plaza modu (masaüstü eşyası)
Bugünkü v3. Dikey bina, çerçevesiz. Ofis ve detay açılınca pencere biçim değiştirir (§4).

### b) Şerit modu: tek satır, ekranın üst ortasında
```
 ⌄  [▶ 3]  Fluff Frenzy · v70 arena prototipi  ▓▓▓░░ 3/5   🧑‍💻 Piksel Şefi Blender'da    [! 1]
```
- Yükseklik ~26 px, genişlik içerik kadar (en fazla ~640 px). Yarı saydam koyu hap, yuvarlak köşeli. Varsayılan konum ekranın üst ortası (ETS2'deki boş şerit). Sürüklenebilir, konum hatırlanır.
- **Tamamen tıklama geçirir** (oyun etkilenmez). Yalnız mod tepsiden değiştirilir. İstenirse "fare üstündeyken tıklanabilir" seçeneği.
- İçerik her 5 sn'de bir sıradaki etkin işe geçer (kayarak): çalışan oturum → adımı → işçisi ne yapıyor. Solda minik canlı piksel ikon (yazan kişi, dönen dişli, büyüteç). Bekleyen varsa sağda sarı `! 1` zıplar.
- Hiç iş yoksa küçülüp yalnız `☕` olur ya da tamamen saklanır (seçenek).
- 3B kapalı: yalnız 2B çizim, çok hafif.

### c) Yalnız bildirim modu
- Hiçbir şey görünmez. Bir olay olunca köşeden **tatlı bir kart** kayarak gelir, 6 sn kalır, gider:
  - "✓ Fluff Frenzy · tasarımcı planı bitti, seni bekliyor" (müdür portresi + "!")
  - "☕ Piksel ve Poligon Şefi işini bitirdi (14 dk, 23 araç)"
  - "⚠ Uğrak · bir oturum 10 dk'dır yanıt vermiyor"
- Olaylar: oturum turu bitti ve soru soruyor (en önemli), oturum turu bitti, işçi bitti, işçi takıldı. Hangisinin bildirileceği ayarlanabilir; varsayılan yalnız ilk ikisi.
- Kart da tıklama geçirir. Üst üste gelirse sıraya girer. Konum: sağ üst (varsayılan) ya da şeridin altı.
- **Şerit ve plaza modlarında da** bu bildirimler çıkar (şeritte satır kısa süre sarıya döner ve yazı değişir).
- İsteğe bağlı minik "ding" sesi (varsayılan kapalı).

### Önemli sınır: tam ekran oyunlar
Windows'ta **"özel tam ekran" (exclusive fullscreen)** çalışan bir oyunun üstüne hiçbir pencere çıkamaz. Şerit ve bildirim yalnız **kenarlıksız pencere (borderless / windowed fullscreen)** modundaki oyunlarda görünür.
ETS2 ve çoğu modern oyunda bu ayar var. Kullanıcıya ilk açılışta bir kez söylenir.
Yedek yol: Windows'un kendi bildirimi (eylem merkezi). Bu da oyun sırasında "odak yardımı" tarafından susturulabilir, o yüzden yedek olarak kalır.

### Otomatik mod (sonra, isteğe bağlı)
Ön plandaki pencere tam ekransa plaza otomatik olarak şerit moduna geçer, masaüstüne dönünce geri gelir. Pencere bilgisini almak için küçük bir yardımcı gerekir (Godot tek başına göremez). Bu yüzden ilk sürümde elle seçilir.

## 4. Görünüm başına pencere biçimi
| Görünüm | Biçim | Neden |
|---|---|---|
| Plaza | dikey ~420×660 | bina uzun |
| Ofis | **yatay** ~720×460: solda diorama, sağda oturum kartları sütunu | ofis geniş, kartlar yan yana okunur |
| Detay | yatay, ofisin sağ yarısında dosya kartı | diorama solda görünür kalır |
| Şerit | ~640×26 | tek satır |
| Bildirim kartı | ~320×72 | köşe kartı |
Geçişte pencere kısa bir animasyonla (0,2 sn) yeni biçime büyür ya da küçülür. Bina konumu sabit kalır (sağ alt köşe çapa), ekran dışına taşmaz.

## 5. Hafiflik ve exe
- **Exe:** Godot ile `Ofis.exe` (tek dosya, ~80 MB, gömülü pck) olarak dışa aktarılır. Godot editörü gerekmez. `build/Ofis/` klasörüne konur.
  İsteğe bağlı "Windows açılınca başlat" (Başlangıç klasörüne kısayol). Açmak kullanıcının seçimi.
- **Bugünkü maliyet:** ~200 MB RAM, tek çekirdeğin %2–5'i (8 çekirdekte toplamın ~%0,5'i). Tek başına sorun değil. Ama "masaüstü eşyası" için hedef daha düşük:
  - Şerit ve bildirim modlarında 3B **tamamen kapalı** (sahneler serbest bırakılır): hedef < 120 MB, CPU ~%0,5 tek çekirdek.
  - Plaza modunda hedef < 200 MB tepe. Okuyucunun ilk taramasındaki 12 MB'lık geniş okuma küçültülür (tepe 272 MB → hedef < 220).
  - Arka planda (bina görünmezken, başka pencere tam ekranken) animasyon durur, yalnız veri 5 sn'de bir okunur.
- Kıyas: Rusty's Retirement, Bongo Cat gibi masaüstü oyunları Unity ile benzer ya da daha fazla RAM kullanır. Yine de şerit modu en hafif seçenek olur.

## 6. Test pencereleri artık odak çalmaz (yapıldı, doğrulanacak)
- Neden: Godot penceresi önce açılıp **sonra** ekran dışına taşınıyordu. Açıldığı anda odağı çalıyordu.
- Çözüm: Testler projenin geçici bir kopyasında (`%TEMP%\ofis_test_kopyasi`) çalışır. Kopyaya `override.cfg` yazılır: pencere **odak almadan** (`no_focus`) ve **ekran dışında doğar**, hep üstte değildir.
  Gerçek projeye bu dosya yazılmaz. `tools/test_kopyasi.ps1`, `calistir_v3.ps1`, `perf_v3.ps1`.
- Doğrulama: kullanıcı oyunda değilken bir test koşusu yapılır ve ön plan penceresinin değişmediği ölçülür.
- Fluff Frenzy'nin görsel QA botu da pencereli çalışıyorsa aynı sorun orada da olabilir. Ayrı iş olarak bildirilecek.

## Sütunlara uyum
1. Bir bakışta durum → şerit ve bildirim, bu sütunun tam ekrandaki karşılığı.
2. Sevimli ve sessiz → tıklama geçiren şerit, odak çalmayan testler, kapalı varsayılan ses.
3. Gerçek iş → kariyer verisi gerçek; şirketler gerçek işten çıkıyor.
4. Bina büyür → kariyer, "Ayın çalışanı", yeni şirket kurma.

## Öncelik (öneri)
1. Odak düzeltmesinin doğrulanması (yapıldı) + **exe**
2. **Bildirim modu** (en çok istenen: oyun oynarken "bitti" haberi)
3. **Şerit modu** + tepsi menüsü
4. İşten şirket çıkarma + "Yeni gelenler"
5. Kariyer kartı + Ayın çalışanı
6. Ofis yatay biçim
7. (sonra) Otomatik mod geçişi

## Kullanıcının kararları (2026-11-25)
1. **Şerit taşınabilir:** Şeridin sol ucunda küçük bir tutamaç (⋮⋮) var. Yalnız tutamaç tıklanır, sürükleyince şerit taşınır. Konum hatırlanır. İlk açılışta üst ortada durur. Şeridin geri kalanı tıklama geçirir.
2. **Oyunlar çoğunlukla tam ekran.** Bu yüzden **ses birinci kanal**: ses her oyunun üstünden duyulur.
   Görsel şerit ve kart çok-düzlem (Win10/11 "tam ekran iyileştirmeleri") sayesinde birçok tam ekran oyunda yine de görünebilir; kullanıcının oyunlarında denenecek.
3. **Ses var, güzel bir bildirim sesi.** Kodla üretilen özgün sesler (`tools/gen_ses.js` → `ses/*.wav`):
   - "seni bekliyor": sıcak, 3 notalı çan
   - "oturum bitti": 2 nota
   - "işçi bitti": yumuşak tık, varsayılan kapalı
   Ses düzeyi ve sessiz seçeneği tepside.
4. **Test pencereleri:** Odak sorunu **çözüldü ve ölçüldü**. Testler ayrı, görünmez bir Windows masaüstünde (`tools/gizli_masaustu.ps1`) çalışıyor. Ölçümde, kullanıcı ETS2'deyken, ön plan 275/275 örnekte ETS2'de kaldı. `override.cfg` yöntemi yetmemişti (7 sn odak çaldı).

## Bu turun kapsamı
exe + tepsi simgesi + bildirim modu (kart + ses) + şerit modu (taşınabilir) + mod hafızası + hafif modlarda 3B kapalı.
Şirket çıkarma, kariyer ve yatay ofis sonraki turda.
