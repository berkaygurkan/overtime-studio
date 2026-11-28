# Overtime v9.2: otomatik proje adı, 8-bit logolar, şirket maketleri (uygulama sözleşmesi)

*2026-11-25 · yönetici (Opus). Kaynak tasarım: `TASARIM_V9_SIRKET_TEMALARI.md`. İki işçi paralel çalışır, dosyalar ayrıdır.*

## Kullanıcı kararları
- Kat adları: **Ortak Ofis** (eski Merkez) ve **Serbest Masa** kalır. Platform: **Chalk & Felt** (eski Oyun Salonu; `ayarlar.json` güncellendi, `yeniden_adlandir` "Oyun Salonu" -> "Chalk & Felt"). atlas 9c04f657 Başka'da kalır.
- Kullanıcının isteği: "isim diğer oturumda değişti ama Overtime'da hâlâ eski ad; **otomatik değişmeli**".

## İş A: altyapı (işçi 1). Dosyalar: `okuyucu.gd`, `isimler.gd`, `sahne_ofis.gd`, yeni `scripts/proje_kimlik.gd`, `scripts/logo.gd`, testler
### A1. Otomatik proje adı (`ProjeKimlik`)
- Bir şirketin proje klasörü: o şirkete düşen oturumların en sık görülen cwd'si. Override: `ayarlar.json` -> `proje_klasoru {şirket: yol}`.
- Ad kaynağı (sırayla; YALNIZ OKU, proje klasörüne asla yazma):
  1. `project.godot` -> `config/name="..."`
  2. `CLAUDE.md` ilk `# ` başlığı yalnızca "(eski ... adı" kalıbı varsa: `# Chalk & Felt (eski çalışma adı: Bilardo Salonu)` -> "Chalk & Felt"
  3. `package.json` -> `displayName` (`name` DEĞİL; küçük harfli paket adları kat adı olmaz)
- Uygulama kuralı: bulunan ad ≠ geçerli şirket adı **ve** biri ötekini (büyük/küçük harf duyarsız) içermiyorsa şirket yeniden adlandırılır
  (ör. "Overtime" ⊂ "Overtime Studio" -> değişmez). `ayarlar.json` -> `ad_sabit: [şirket…]` bu şirketleri hariç tutar. Grup ana şirketleri
  ve birden çok proje klasörü olan şirketler (Serbest Masa, Ortak Ofis, Başka) otomatik adlandırılmaz.
- Yeniden adlandırma = dinamik `yeniden_adlandir` girdisi: kullanıcı katmanındaki müdür adı, havuz ataması, `mudur_kat` ve `oturum_sirket` taşınır
  (`Isimler.gecis_uygula` mantığını eski->yeni sözlüğüyle çağır). `sirketler` anahtar sözcükleri yeni ada geçer; eski ad anahtar sözcük olarak eklenir.
  `Okuyucu.ESLEME_SURUM`++ (Puantaj önbelleği yeniden hesaplanır).
- Okuma maliyeti: klasör başına önbellek (dosya mtime); en sık 5 dakikada bir. Okuyucu sözleşmesine (`VERI_SOZLESMESI.md`) "proje klasöründen salt okunan dosyalar" bölümü ekle.
### A2. 8-bit logo (`Logo`)
- Kaynak ara (proje klasörü, derinlik ≤3; `.godot`, `node_modules`, `build`, `.git`, `_yedek*`, `addons` hariç):
  `project.godot` `config/icon` (res:// -> klasör), sonra adı `logo*`, `icon*`, `favicon*`, `simge*` olan png/svg/webp/jpg. Override: `ayarlar.json` -> `logolar {şirket: yol}`.
- 8-bit dönüşüm: alfa sınır kutusuna kırp, uzun kenar 32 px (önce alan ortalamalı küçültme), ≤12 renge indir, alfa 0/1 eşik, 1 px koyu dış çizgi.
- Logo yoksa addan üret: şirket renginde (`Yazi.sirket_renk`) 32×32 rozet + baş harfler (en çok 3: "C&F", "FF", "MS", "OO" gibi) kodla çizilmiş 5×7 piksel fontla.
- Önbellek: `user://logolar/<şirket-hash>.png` (kaynak yolu + mtime değişince yeniden üret). Test modunda `%TEMP%` altına.
- Ofis görünümü: arka duvarda, nearest filtreli quad (Sprite3D ya da doku), şirket adı plakasıyla çakışmaz. Plazada logo YOK (yer yok).
### A3. Maket altyapısı
- Tema seçimi: `ayarlar.json` -> `temalar {şirket: tema}`. Yoksa anahtar sözcük tahmini (şirket adı + cwd): oyun/game -> `atari`, web/site -> `monitor`, mobil/app -> `telefon`, yoksa `tahta`.
  Varsayılan atamalar: Chalk & Felt=`bilardo`, Fluff Frenzy=`pelus`, MarketSuite=`tezgah`, Uğrak=`takvim`, Overtime Studio=`plaza`, Makine=`disli`, Başka/Serbest Masa=`monitor`, Ortak Ofis=`tahta`.
- Yerleşim: ofisin boş köşesinde; masaları/kafeteryayı itmez. Maket ayak izi `Maketler.boyut(tema)` ile gelir; sahne bunu ayırır.
- Davranış: `working` durumundaki işçi (yalnız işçiler, müdür değil) 20–40 sn'de bir, 4–8 sn maketin başına yürür; maketin verdiği çalışma noktasında rolüne uygun durur,
  `Maketler.etkilesim(...)` ile hareket eder, sonra masasına döner. Aynı anda ≤2 kişi. Yoğunluk: `sakin` kimse gitmez; `normal` 1×; `yogun` 1,5×; `haldir` 2× + maket parlar.
  Yol: masa ve diğer kişilerin içinden geçmeyen basit bir koridor (önce masadan koridora, sonra makete). Kimse maketin içinde durmaz.
- Süs animasyonları ≤5 fps (`_t` biriktir, 0,2 sn'de bir uygula). Şerit/bildirim modunda maket yoktur (3B sahne zaten serbest).
- Test kancası: `OFIS_TEMA=<tema>` her şirkete bu temayı zorlar; `app.maket_zorla(tema)`; `OFIS_MAKET_ZIYARET=1` ziyaret aralığını 2–3 sn yapar (ekran görüntüsü için).
- A turunda `Maketler` yoksa geçici bir kutu yer tutucu kullanılabilir. Arayüz aşağıda; B işçisi gerçek dosyayı yazar.

## İş B: maketler (işçi 2). Dosya: yalnız yeni `scripts/maketler.gd` + kendi önizleme aracı `tools/maket_onizleme.gd`
`class_name Maketler`, yalnız statik fonksiyonlar, `Modeller.p/grup/mat` yöntemiyle kodla low-poly; tema başına ~40–100 satır.
```
static func temalar() -> Array                       # ["bilardo","pelus","tezgah","takvim","plaza","disli","atari","monitor","telefon","tahta"]
static func boyut(tema: String) -> Vector2           # ayak izi (x, z) dünya birimi; hepsi ≤ 1.8 × 1.3, yükseklik ≤ 1.3
static func kur(tema: String, renk: Color) -> Node3D # kök orijini ayak izinin merkezi, zemin y=0; ön yüz +z (kameraya bakar)
static func noktalar(tema: String) -> Array          # [{pos: Vector3 (yerel), yaw: float, rol: String}] en az 3; rol: "asset-ustasi","test-kosucu","uygulayici","kidemli","tarayici","*"
static func etkilesim(maket: Node3D, kisi: Node3D, rol: String, n: int) -> void   # n = 5 fps kare sayacı; kişinin kol/poz hareketi + maket tepkisi
static func sus(maket: Node3D, n: int, seviye: String) -> void                      # boşta süs (≤5 fps), haldir'de parlama
```
Temalar ve rol hareketleri (kaynak tablo `TASARIM_V9_SIRKET_TEMALARI.md`):
- `bilardo`: yeşil çuhalı masa, ahşap kenar, 6 cep, birkaç renkli top + beyaz top, ıstaka. Sanatçı fırçayla boyar; test uzmanı ıstakayla vurur, top yuvarlanır; geliştirici masanın altında (eğilmiş/yatık).
- `pelus`: dev peluş tavşan + 2 oyuncak ayı. Sanatçı dikiş diker; test uzmanı ayıyı sıkar (ayı ezilir/büyür + "squeak" parçacığı/simgesi).
- `tezgah`: dükkân tezgâhı, kutular, yazar kasa. Kutu taşıma, etiket yapıştırma.
- `takvim`: büyük duvar takvimi + randevu panosu (ayaklı). Not kâğıdı yapıştırma (yeni renkli not belirir).
- `plaza`: kendi binasının minyatürü (kapalı cam bina, pencereler). Işıkları yakma (pencereler sırayla yanar).
- `disli`: çark/dişli makinesi. Anahtarla sıkma, dişli döner.
- `atari` (atari kabini), `monitor` (dev monitör), `telefon` (dev telefon), `tahta` (beyaz tahta): genel yazma/çizim hareketi.
Kabul: her tema tek ekran görüntüsünde tanınır ("bu bilardo masası mı?" -> evet). Önizleme: `tools/maket_onizleme.gd` 10 temayı ızgarada, ofis kamera açısıyla
(PITCH 27, YAW 20, ortografik, `sahne_ofis.gd` ile aynı) ve yanında örnek bir kişi (`Modeller.kisi`) ile render eder -> `shots/v92_maketler.png` + tema başına `shots/v92_maket_<tema>.png`.
