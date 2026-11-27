# Ofis v5 — "Bir bakışta anla" (tasarımcı kararları)

*2026-11-25 · Girdi: kullanıcının v5 denemesi + `QA_RAPOR_v5.md` · Durum: uygulanacak*

## Kullanıcı ne dedi → altta yatan sorun → karar
| Gözlem | Altta yatan sorun | Karar |
|---|---|---|
| "Poligon Pınar nedir, saçma; Türkçe olmasın" | Esprili Türkçe isimler kullanıcıya gereksiz geliyor. İsim rolü anlatmıyor, ezberlenmesi gerekiyor | Kısa, sıcak, **uluslararası** isimler + her zaman yanında **sade rol** (§1) |
| "Poligon Pınar'ı tanımıyorum, hangi proje hangi iş yeter" | Bilgi sırası yanlış: kişi önde, iş arkada | Her özette sıra: **Proje → iş → (kim)**. İsim yalnız ikincil (§2) |
| "v75 boss doruk tarifini… ne olduğunu anlamıyorum" | Şerit planın iç adım metnini gösteriyor (oturumun kendi jargonu) | Şerit **oturum başlığını** gösterir, adım metnini değil. Adım yalnız detayda (§2) |
| "Bant daha kalın, köşeli/yuvarlak, renk işe göre soldan sağa değişsin; Fluff Frenzy hep aynı renk, Merkez ayrı" | Şerit kimliksiz. Hangi projede olduğunu renk söylemiyor | Şerit **şirket rengiyle** dolar, iş değişince renk **soldan sağa silinerek** geçer. Şirket rengi her yerde aynı (§3) |
| "Merkez'e tıklayınca Fluff Frenzy'ye gidiyor" | Tıklama alanı ile kat eşleşmesi hatalı (QA'da ayrıntı) | Hata, düzeltilir. Tıklama hedefi kat **anahtarıyla** çözülür, sıra numarasıyla değil |
| "Orta tekerleğim çalışmıyor, aşağı indiremiyorum" | Kaydırma yalnız tekerlekle yapılabiliyor | Her kaydırılabilir alanda **sürüklenebilir kaydırma çubuğu** + içeriği sol tuşla tutup sürükleme + ▲▼ düğmeleri |
| "Bu projeye isim bulup ona da ofis açalım" | Bu oturum klasör yüzünden Fluff Frenzy katına düşüyor | Projenin adı + **başlık anahtar kelimesiyle şirket ataması** (§4) |

## 1. İsimler (kalıcı çalışanlar)
- İlke: 1–2 heceli, telaffuzu kolay, rolü **çağrıştıran ama söylemeyen** isim. İsim hep sade rolle birlikte yazılır: "Max · Geliştirici".
- Kullanıcı Fluff Frenzy müdürü için "Geronimo"yu seçti, o kalır.

| Kim | İsim | Rol etiketi (her yerde) | Neden |
|---|---|---|---|
| kidemli (Opus) | **Ada** | Kıdemli Mühendis | Ada Lovelace'a selam; kıdem hissi |
| uygulayici (Sonnet) | **Max** | Geliştirici | kısa, enerjik, "işi yapan" |
| asset-ustasi (Sonnet) | **Iris** | Görsel Sanatçı | göz, renk |
| test-kosucu (Sonnet) | **Otto** | Test Uzmanı | "oto"-test, sağlam |
| tarayici (Haiku) | **Pip** | Stajyer | minik, hızlı |
| serbest (general-purpose, Explore, Plan, web-fetch…) | **Sam** | Araştırmacı | her işe koşan |
| Fluff Frenzy müdürü | **Geronimo** | Müdür | kullanıcı seçti |
| MarketSuite müdürü | **Morgan** | Müdür | |
| Uğrak müdürü | **Ruby** | Müdür | |
| diğer şirketler (havuz) | **Felix, Juno, Milo, Vera** | Müdür | |
- Aynı şirkette ikinci ana oturum: "**Geronimo #2**" (uzun "yardımcısı 1" yerine). Rol etiketi: "Müdür (2. masa)".
- Kullanıcı yine sağ tık → "Adını değiştir…" ile değiştirebilir.

## 2. Bilgi sırası: Proje → iş → kim
- **Şerit** (tek satır):
  `[⌂ Plaza] ▌ FLUFF FRENZY ▐  Boss tasarımı  ▓▓▓▓░ 5/8   👤 Max çalışıyor   [! 1]`
  - Şirket adı kalın, büyük harf, kendi renginin üstünde (sol blok).
  - **Oturum başlığı** (kullanıcının Claude'da gördüğü başlık; plan adımı DEĞİL), en fazla ~28 karakter, sözcük sınırında kısaltılır.
  - İlerleme çubuğu + "5/8": yalnız plan varsa.
  - Sağda tek kısa durum: çalışan bir işçi varsa "Max çalışıyor", müdür kendisi çalışıyorsa "çalışıyor", bekliyorsa sarı "seni bekliyor".
  - Plan adımının metni şeritte yok. Detayda "Şu an: …" satırında durur.
- **Bildirim kartı:** 1. satır **şirket** (renkli), 2. satır **oturum başlığı**, 3. satır sade sonuç: "bitti, seni bekliyor" / "Max işini bitirdi · 14 dk". Müdür adı 3. satırda yalnız gerekiyorsa.
- **Plaza/ofis hover kartı:** "Max · Geliştirici", altında "Fluff Frenzy · Boss tasarımı" ve durum.

### Şerit iki satır (kullanıcının isteği, 2026-11-25)
Şerit 48 px yükseklikte, iki satır:
```
 ⌂ │ FLUFF FRENZY │ Boss tasarımı                    ▓▓▓▓░ 5/8      [! 1]
   │              │ Max · Geliştirici — boss animasyonunu Blender'da yapıyor · 12 dk
```
- **1. satır (sabit, kalın, 14 px):** şirket · oturum başlığı · ilerleme · bekleyen rozeti. Kullanıcı yalnız buna bakarak "hangi proje, hangi iş"i anlar.
- **2. satır (değişen, ince, 12 px, biraz soluk):** o işin ayrıntısı, şu kaynaklardan **sırayla döner**:
  1. Çalışan işçi: "Max · Geliştirici — <işçinin iş tanımı> · 12 dk". Birden çok işçi varsa her biri sırayla.
  2. Müdür kendisi çalışıyorsa: "Şu an: <plan adımı>". Ham adım metni 1. satırda değil, burada durur. Sözcük sınırında kısaltılır.
  3. Son araç: "son: Blender'da çalışıyor / test koşuyor / dosya okuyor / web'de arıyor". Araç adları bu sade fiillere çevrilir.
  4. Son özet (wrap-up) varsa ilk cümlesi.
- **Zamanlama:** 2. satır **6 sn'de bir** sıradaki bilgiye geçer, aşağıdan yukarı kayarak (0,3 sn). 1. satırdaki iş (oturum) **12 sn'de bir** sıradaki etkin oturuma geçer; şirket değişiyorsa renk soldan sağa silinir.
  **Gelişme olunca** (yeni adım, işçi başladı/bitti, bekleme) sıra beklenmez: ilgili oturum hemen öne alınır, 2. satır olayı yazar ("✓ Max işini bitirdi · 14 dk") ve 8 sn öyle kalır.
- Tek etkin iş varsa 1. satır sabit kalır, yalnız 2. satır döner. Hiç iş yoksa şerit tek satıra iner: "☕ Overtime sakin — 3 şirket, bekleyen yok".
- Fare şeridin üstüne gelince döngü durur (okuyabilsin diye). Hap tıklama geçirdiği için bunu yalnız tutamak alanında yapabiliyorsak yapılır; yapamıyorsak atlanır.

### Chat başlıkları eskiyor (kullanıcı, 2026-11-25)
Sorun: Claude kenar çubuğundaki başlık oturum açılırken bir kez konuyor ("Fluff Frenzy v74 …"), iş ilerleyince güncellenmiyor.
Oturum v75'i bitirip "v76'ya geçeyim mi?" diye soruyor ama bildirim eski başlığı gösteriyor. Başlık **iş adı olarak güvenilmez**.
Karar: "bu oturum şu an ne yapıyor" metni şu sırayla seçilir; başlık en sona düşer:
1. **Son soru** (wrap-up `ask`): "v76'ya geçeyim mi?". Bekleyen oturumda bildirim ve şeridin asıl metni budur.
2. **Son özetin ilk cümlesi** (wrap-up `recap`): "v75 bitti: boss doruk saldırısı eklendi."
3. **Şu anki plan adımı** (in_progress): çalışırken.
4. **Kullanıcının son isteğinin ilk ~8 sözcüğü** (`last-prompt`).
5. Chat başlığı: yalnız hiçbiri yoksa.
- Uygulama: okuyucu her müdür için `soru` metnini (ask) ve `guncel_is` alanını üretir; sözleşmeye eklenir. `title` bilgi olarak kalır, detayda soluk olarak görünür.
- **Bildirim kartı:** 1. satır şirket, 2. satır **soru** ya da özet ("v76'ya geçeyim mi?"), 3. satır "Geronimo bekliyor · 2 dk önce".
- **Şerit 1. satır:** şirket · `guncel_is` (en fazla ~32 karakter, sözcük sınırı). 2. satır dönen ayrıntılar (yukarıda).
- **Sürüm numarası:** `guncel_is` içinde "v\d+" geçiyorsa olduğu gibi kalır; eski başlıktaki numara gösterilmez.

## 3. Şirket rengi ve şerit görünümü
- Her şirketin tek bir rengi var: plaza kat şeridi, ofis kartları, şerit ve bildirim kartında hep aynı renk. Renk şirket adından tohumla, okunur 8 renklik paletten seçilir. Kullanıcı sonra değiştirebilir.
- **Şerit:** 48 px yüksek, iki satır (eskisi 28), 12 px köşe yarıçapı, 2 px açık kenar çizgisi, hafif iç gölge. Sol blok şirket renginde dolu, metin rengi parlaklığa göre seçilir. Sağ kısım şirket renginin koyu tonu.
- **Geçiş:** iş (oturum) değişince yeni şirket rengi **soldan sağa silinerek** dolar (0,5 sn, yumuşak). Metin hafif aşağıdan kayarak değişir. Aynı şirket içinde iş değişirse yalnız metin kayar, renk aynı kalır.
- Bekleyen olay: renk değişmez, sağdaki "! 1" rozeti zıplar ve 4 sn sarı parlar.

## 4. Bu projenin adı ve kendi ofisi
Öneriler (tescilli marka / Anthropic adı yok):
1. **Overtime** — "mesai". Çalışanlar senin yerine fazla mesai yapıyor. Kısa, esprili. **Tavsiye.**
2. **Deskmates** — masa arkadaşları. Sıcak, sevimli.
3. **Hightower** — gökdelen. Daha ciddi.
- **Kullanıcı "Overtime"ı seçti (2026-11-25).** Uygulamanın adı Overtime: pencere başlığı, exe adı (`Overtime.exe`), tepsi ipucu, çatı neonu "OVERTIME". Plaza'nın adı da "Overtime Plaza". Bu projenin şirketi "Overtime Studio" adıyla plazada kendi katında durur.
- **Şirket ataması** (TASARIM_V4 §2'nin ilk adımı):
  - `ayarlar.json` → `sirketler: {"Overtime": ["ofis", "8-bit", "plaza", "overtime"], "Fluff Frenzy": ["fluff", "pelus", "patch", "tess", "v7"], "MarketSuite": ["marketsuite", "market-suite"], "Uğrak": ["uğrak", "ugrak", "randevu"]}`.
  - Oturum başlığında (küçük harf) anahtar kelime geçerse o şirket olur. Geçmezse klasörden gelen kat geçerli.
  - Kullanıcının elle taşıması (sağ tık → "Şirkete taşı") sonraki turda.

## 5. Kaydırma
Detay kartı, arşiv listesi, ofis kart sütunu ve plaza katlarında:
- Sağ kenarda **sürüklenebilir kaydırma çubuğu**: en az 10 px geniş, tutamak en az 32 px yüksek, üstüne gelince kalınlaşır.
- **Çubuğun boşluğuna tıklama** bir sayfa kaydırır.
- **İçeriği sol tuşla tutup sürükleme** (4 px eşik; tıklamalarla karışmasın).
- Tekerlek çalışmaya devam eder.

## Test uzmanı bulguları (QA_RAPOR_v5.md) → karar
1. 🔴 **Merkez → Fluff Frenzy:** iki katın `key`'i aynı, çünkü anahtar transcript klasöründen geliyor (`okuyucu.gd:66-68`, `uygulama.gd:489` ilk eşleşmeyi alıyor).
   → Kat anahtarı = **şirket adı** (anahtar kelime ataması sonrası), benzersizliği garanti edilir. Plazadan kişi tıklanınca arkadaki diorama da kişinin kendi katı olur (`uygulama.gd:1005`).
2. 🟠 **Kaydırma yalnız tekerlekle:** bu belgenin §5'i. Ayrıca ↑/↓/PgUp/PgDn tuşları. Ofis arşivi ve etkin oturum listesi de kaydırılabilir olur, "en fazla 3" sınırı kalkar.
3. 🟠 **Kat ataması klasöre bağlı, kat başına 4 oturum sınırı ana oturumu gizliyor:** §4 anahtar kelime ataması.
   Plazada katta en fazla 4 masa görünür + "+N" rozeti. Ofiste hepsi listelenir.
4. 🟠 **Müdür adları kayıyor** ("Geronimo" oturum kimliği sırasına göre dağılıyor):
   → Bir oturuma ilk görüldüğünde kalıcı bir sıra numarası verilir ve `user://ofis_ayarlar.json` → `mudur_sira: {oturum_id: n}` içinde saklanır.
   1 = Geronimo, 2 = Geronimo #2… Numara tarama sırası değişince değişmez. Oturum arşive düşüp 7 gün görünmezse numarası boşalır.
5. 🟠 **Şerit:** `last_text` düşüyor ve markdown temizlenmiyor (`[v70r oturumu](#local_…`). → Bütün metinler `Yazi.duz` ile markdown'dan ve bağlantılardan arındırılır. Şerit `guncel_is` sırasını kullanır. "▶ N" o şirketin sayısı olur, genel sayı değil.
6. 🟡 **Kaydırma konumu indeks tabanlı:** konum kat anahtarına bağlanır.
   **Bildirim modunda ⌂ yalnız kart görünürken var:** tepsi + sağ alt köşede 3 sn beliren minik "⌂ Overtime" hatırlatıcı (yalnız mod açılışında). `affine_invert det == 0` günlük hatası temizlenir.

## Kabul
1. QA_RAPOR_v5'teki 🔴 tıklama hataları kapalı. Merkez'e tıklayınca Merkez açılır; kaydırma, ölçek değişimi ve veri yenilemesinden sonra da doğru kat açılır.
2. Şerit ilk bakışta "hangi proje, hangi iş" sorusunu cevaplar. İç adım metni şeritte yok. Renk şirkete göre, geçiş soldan sağa.
3. Detay kartı fareyle (çubuk ya da sürükleme) tekerleksiz kaydırılabiliyor.
4. Bu proje kendi katında ("Overtime") görünüyor, Fluff Frenzy'de değil.
5. Bütün isimler §1 tablosundaki gibi. Türkçe esprili isim yok.
