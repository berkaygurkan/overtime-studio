# Ofis v3 — "Masaüstündeki plaza" (tasarımcı + test uzmanı)

*2026-11-25 · Girdi: kullanıcının v2 geri bildirimi + `QA_RAPOR_v2.md` · Durum: uygulanacak*

## Kullanıcının geri bildirimi → altta yatan sorun → karar
| Gözlem | Altta yatan sorun | Karar |
|---|---|---|
| "Bazı yazılar okunmuyor, beyaz olanlar mesela" | Yazılar 180×270 iç çözünürlükte çiziliyor (yarım çözünürlük), Label3D tabelalar küçük, açık zemin üstünde beyaz yazı var | **Bütün yazılar tam çözünürlükte, 2B katmanda** (3B'den konuma izdüşüm). Font Nunito (zaten diskte, OFL). Her yazının arkasında koyu plaka ya da kontur. Açık zemin üstünde beyaz yazı yasak. En küçük yazı 11 gerçek piksel. Kontrast ≥ 4.5 |
| "Plaza biraz daha güzel olsun" | Kule düz bir kutu. Yaşam yok, içerisi zor görünüyor | Ön cephe kesit (cut-away), içerisi görünsün. Taban adası, çatı bahçesi, gece neonları, şirket logoları (§Plaza) |
| "Çalışılan yerlerde karakterlere tıklayıp bakabiliriz" | Plazadaki figürler yalnız silüet, tıklanmıyor | Plazadaki **her kişi tıklanabilir** (hover kartı, tık → detay). Kat boşluğuna tıklamak → ofis |
| "Çerçevesi olmasa, Ropuka's gibi, kare değil, ofis şeklinde" | Pencere bir uygulama penceresi gibi duruyor, masaüstü nesnesi gibi değil | **Çerçevesiz, şeffaf, bina şeklinde pencere** (§Masaüstü nesnesi) |
| "Anlaşılır olmasını bekliyorum" | Simgelerin anlamı açıklanmıyor, tıklanabilir şeyler belli değil | Durum dili tek ve tutarlı (§Durum dili), "?" lejantı, el imleci, hover çerçevesi |

## Sütunlar (değişmedi, vurgu değişti)
1. **Bir bakışta durum** → artık "bir bakışta **okunur** durum": okunmayan yazı bir hatadır.
2. **Sevimli ve sessiz** → masaüstünde bir eşya gibi durur. Çerçeve yok, odak çalmaz.
3. **Gerçek iş** → her figür gerçek bir oturum ya da işçi, her figür tıklanır.
4. **Bina büyür**.

## Masaüstü nesnesi (çerçevesiz pencere)
- Pencere: kenarlıksız, **şeffaf arka plan** (`transparent` + `per_pixel_transparency`, viewport şeffaf), görev çubuğunda simge yok.
  Pencere biçimi `DisplayServer.window_set_mouse_passthrough(çokgen)` ile bina silüetine ayarlanır. Windows'ta bu çokgen hem tıklama hem **çizim** bölgesidir:
  çokgen dışı masaüstüne geçer ve çizilmez. Görünüm değişince (plaza / ofis / detay / ipucu kartı) çokgen yeniden hesaplanır; açık olan kartın ve panelin alanı çokgene eklenir.
- **Taban adası:** Bina, kaldırımlı küçük bir "şehir adası"nın üstünde durur. Kaldırım, 2 ağaç, sokak lambası, bank, minik saksılar, kenarda beton kesit. Ropuka'nın adası gibi ama şehirli.
- **Kontroller:** Başlık çubuğu yok. Fare binanın üstüne gelince çatının yanında 3 küçük piksel düğme belirir: ✕ kapat, – küçült, 📌 hep üstte aç/kapa. Fare uzaklaşınca kaybolur.
- **Taşıma:** Sol tuşla boş bir yere (kişi ya da kat değil) basıp 4 pikselden fazla sürükleyince taşınır. Kısa basış tıklama sayılır. Konum `user://ofis_ayarlar.json`'a kaydedilir ve açılışta geri yüklenir.
- **Sağ tık menüsü** (piksel menü): Geri (alt görünümdeyken), Hep üstte ☐, Boyut 1× / 1,5× / 2×, Lejant, Kapat.
- **Hep üstte varsayılan: kapalı.** Bina masaüstünde bir eşya gibi durur, diğer pencerelerin üstüne çıkmaz. Kullanıcı isterse menüden ya da düğmeden açar (oyun oynarken rahatsız etmemesi için).

## Plaza (seviye 1)
- Kule biraz daha geniş ve alçak: en fazla 5 kat görünür, fazlası kaydırma tekerleğiyle. Kat yüksekliği ~70 gerçek piksel, böylece kişiler büyük görünür.
- **Ön cephe kesit:** ön cam yarı saydam ve açık (ya da hiç yok), iç mekân doğrudan görünür. Her katta gerçek düzen: müdürler kendi masalarında, çalışan işçiler masada, bitenler kahve köşesinde. Ofis görünümüyle aynı mantık, küçük ölçekte.
- **Şirket kimliği:** kat cephesinde şirket rengi şerit ve basit bir logo (tohumla seçilen şekil: yıldız, daire, üçgen, yaprak, şimşek, kalp). Şirket adı 2B yazıyla, koyu plaka üstünde.
- Kat durumu kat şeridinin sağında rozetlerle: `▶ 2` (yeşil), `! 1` (sarı, zıplar). Bekleyen müdürün başının üstünde de "!" var.
- **Çatı:** çatı bahçesi (bitkiler, bank), klima kutuları, heliport, anten (gece kırmızı yanıp sönen ışık), neon "OFİS PLAZA" tabelası (gece parlar).
- **Gündüz/akşam/gece** (gerçek saat): gökyüzü pencerenin şeffaf olduğu yerde yok, yalnız binanın kendi ışığı değişir. Gece pencereler sıcak sarı, neonlar açık, sokak lambası yanık.
- **Lobi:** resepsiyon masası, döner kapı, "LOBİ" tabelası.
- **Hover:** kişinin üstüne gelince 1 piksel beyaz kontur + isim kartı (ünvan, oturum başlığı, durum). Katın boş alanına gelince kat şeridi parlar + kat özeti. Tıklanabilir her şeyde el imleci.

## Ofis (seviye 2)
- Kat, binadan çıkan **yüzen bir diorama** olarak açılır: beton kenarlı, ofis zemini, yanlarda cam duvar. Pencere çokgeni dioramaya göre genişler.
- En fazla 3 ada. 3 adada diorama genişler (pencere çokgeni büyüyebilir), kişiler küçülmez.
- Oturan kişilerin **yüzü görünür:** kamera tarafına bakan koltuklar tercih edilir, monitörler kişinin arkasında değil önünde durur ve kameraya sırtını döner.
- Özet şeridi diorama altında yüzen kartlar halinde. Her kart: durum çipi (renk + ikon + kelime), başlık, ilerleme çubuğu, işçi sayısı, şu anki adım.

## Detay (seviye 3)
- Yüzen bir "dosya kartı" paneli (kâğıt dokulu, koyu yazı açık zeminde ya da tersi; ikisi asla karışmaz). Diorama arkada görünür kalır.

## Durum dili (her yerde aynı)
| Durum | Renk | İkon | Kelime |
|---|---|---|---|
| Çalışıyor | yeşil | ▶ | Çalışıyor |
| İşçileri izliyor | camgöbeği | … | İşçileri izliyor |
| Seni bekliyor | sarı | ! (zıplar) | Seni bekliyor |
| Boşta / bitti | gri | ✓ | Bitti |
| Takıldı (stale) | turuncu | z | Yanıt yok |
| Eve gitti | soluk | ☾ | Arşiv |
Lejant: sağ tık menüsünde "Lejant" ve ilk açılışta 1 kez gösterilen küçük kart.

## Test uzmanı bulguları (QA_RAPOR_v2.md'den)
Ayrıntı: `QA_RAPOR_v2.md`, kanıtlar `shots/qa2/`. Hepsi v3'te kapatılır:
1. 🔴 Kat tabelaları okunmuyor: Label3D billboard eğik bandın dışına taşıyor, 6–8 iç px (`modeller.gd:962`). → 2B tabela katmanı (yukarıdaki okunurluk kararı).
2. 🔴 7. kattan sonrası sessizce kayboluyor (`sahne_plaza.gd:149`). → kaydırma + "▲ N kat daha" göstergesi. Gizli katta bekleyen varsa göstergede sarı "!".
3. 🔴 Saat hep 14:00, gece modu hiç çalışmıyor. → `Time.get_datetime_dict_from_system()` her dakika.
4. 🟠 Lejant yok. ▶N (plaza) ile 👥N (şerit) farklı şeyler sayıyor. Durum yalnız renkle anlatılıyor (away noktası 1,68:1). İmleç değişmiyor, Esc yok. 0 kat = boş pencere.
   → Durum dili tablosu, sayılar tek tanım (çalışan / toplam açıkça yazılı: "2 çalışıyor · 5 işçi"), el imleci, Esc = geri. 0 katta "Henüz oturum yok" + okuyucu hatası metni.
5. 🟠/🟡 Arşiv başlığı "kapat ✕" ile çakışıyor. Detay zemini yarı saydam, arkası sızıyor (α 0,86 → opak kâğıt kart). Arşiv listesi veri yenilenince kapanıyor (açık kalmalı).
   Hover kartı bayatlıyor ve müdürde hep "Opus" yazıyor: müdür modeli bilinmiyor, rozet gösterilmesin. Düğmeler küçük (18×16) → en az 24×24.
6. Performans: CPU %2–6 ✓, gerçek veride RAM tepesi 291 MB ✗ (hedef 250). → Sahneyi yeniden kurarken eski düğümler `queue_free` + mesh önbelleği paylaşımı kontrol edilsin; ölç.
7. ⚠️ Test altyapısı: `--position -4000,-4000` bu makinede çalışmıyor, test pencereleri sol üstte görünmüş. → `OFIS_TEST=1` ortam değişkeni: uygulama kendi konumlamasını yapmaz, ilk karede pencereyi ekran dışına taşır (`get_window().position`) ve `no_focus` olur. Bütün test betikleri bunu kullanır.

## Kabul ölçütleri (v3)
1. Bütün metinlerde kontrast ≥ 4.5 ve yükseklik ≥ 11 gerçek piksel (test betiği ölçer).
2. Masaüstünde yalnız bina ve ada görünür, köşelerde kutu ya da çerçeve yok. Bina dışına tıklama alttaki pencereye geçer.
3. Plazada her kişi tıklanır ve detay açılır. Kat tıklanınca ofis açılır.
4. İlk kez açan biri 5 saniyede "kim beni bekliyor"u bulur: sarı ! + lejant.
5. CPU < tek çekirdeğin %8'i, RAM < 250 MB.
