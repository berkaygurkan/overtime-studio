# Ofis v2 — "Plaza" tasarımı (tasarımcı tarifi)

*2026-11-25 · Kaynak: kullanıcının v1 geri bildirimi · Durum: onaylandı, uygulanıyor*

## Kullanıcının geri bildirimi → altta yatan sorun
| Gözlem | Asıl sorun | Karar |
|---|---|---|
| "Fluff Frenzy'ye basınca 5 şey var, bunlar chat oturumlarımız mı?" | Evet, her müdür bir chat oturumu. Ama kat görünümü hepsini **ayrıntıyla** döküyor, özet yok. | 3 seviyeli gezinme: **Plaza → Şirket ofisi (sahne + özet) → Oturum detayı**. |
| "Apartman değil, plaza olsun; projeler şirket olsun" | Bina kimliksiz; katlar şirket gibi hissettirmiyor. | Modern cam gökdelen; her kat bir **şirket** (logo rengi, adı, tabelası). |
| "Yan yana dizilmesinler, yukarıdan, farklı masalarda otursunlar, daha 3B" | 2B kesit bir **liste** gibi duruyor; ortam yok. | Ofis **üstten-açılı 3B** (izometrik kamera), açık ofis düzeni, masalar ada ada. |
| "Modern ofis, beyaz yakalı" | 8-bit karakterler çocuksu, kostüm karışık. | Gömlek, kravat, blazer, yaka kartı; modern mobilya (cam bölme, ayakta masa, laptop, bitki, kahve barı). |

## Sütunlara etkisi
1. *Bir bakışta durum* — korunuyor: plaza dışında da "!" ve ışıklar görünür. Özet kartları kat görünümüne geri geliyor.
2. *Sevimli ve sessiz* — "sevimli" artık "şık-sevimli" (chibi oranlı ama beyaz yakalı). Sessiz kural aynı; 3B'de CPU bütçesi kritik.
3. *Gerçek iş* — sahnedeki her kişi gerçek bir oturum/işçi. Sahte figüran **yok** (boş masa boş kalır).
4. *Bina büyür* — yeni proje = plazaya yeni kiracı şirket.

## Görsel yön: "3B pixel-art" (low-poly 3B + düşük çözünürlüklü çizim)
- Godot 3B sahne, **ortografik izometrik kamera**, 180×270 iç çözünürlükte çizilip 2× **en yakın komşu** büyütme → kenarları piksel piksel, ama derinlik, gölge, ışık gerçek 3B.
  (Neden bu, 2B izometrik değil: kodla çizilen 2B izometrik karakterler hantal durur; 3B'de bir kez model yapınca her açıdan, her pozda bedava.)
- Modeller **kodla, ilkel şekillerden** (kutu, kapsül, silindir, küre; Fluff Frenzy'deki "Toys" yöntemi), köşe renkli tek mesh, Blender yok.
- Malzeme: tek toon/flat shader (2–3 ışık bandı), hafif kenar çizgisi (isteğe bağlı), sıcak iç ışık + soğuk dış cam.
- Palet: modern kurumsal — beton gri, açık meşe, beyaz masa, lacivert/antrasit takım, cam camgöbeği, bitki yeşili; şirket rengi vurgu (logo, halı, duvar şeridi).
- Gerçek saat: dışarısı gündüz/akşam/gece (yalnız gökyüzü ve pencere ışığı değişir).

## Seviye 1 — Plaza (açılış)
- 3/4 açıdan modern cam gökdelen, arkada sade şehir silueti, gökyüzü saate göre.
- Zemin: **lobi** (resepsiyon, döner kapı). Üstünde her şirket bir kat (en fazla 6 görünür, fazlası kaydırma ile yukarı). En üstte çatı (anten/heliport + "OFİS PLAZA" tabelası, saat).
- Her kat: dış cephede **şirket tabelası** (ad + renk), pencerelerin ardında masa başında **küçük siluetler** (gerçek kişi sayısı kadar), ışık = etkin.
- Kat cephesinde rozetler: `▶ 2 çalışıyor` `! 1 bekliyor` (yalnız sıfırdan büyükse). Bekleyen varsa pencerede sarı "!" zıplar.
- Fare kat üstüne gelince kat hafif parlar + alt bilgi: "Fluff Frenzy · 3 oturum · 4 işçi çalışıyor".
- Tıkla → kamera kata yaklaşır (0,4 sn), cephe kalkar → Seviye 2.

## Seviye 2 — Şirket ofisi (sahne + özet)
Üst %65: **ofis sahnesi** (izometrik, tüm kat bir bakışta). Alt %35: **özet şeridi**.

### Ofis düzeni (açık ofis, modern)
```
  [cam toplantı odası]      [pencere duvarı: şehir manzarası]
  [Müdür masası A] ── takım adası A (2–4 masa)
  [Müdür masası B] ── takım adası B
  [kahve barı + kanepe köşesi = "bitti" işçiler burada]   [bitki] [asansör]
```
- **Her oturum (müdür) = bir takım adası**: müdürün büyük masası (çift monitör) + yanında işçi masaları. En fazla 3 ada gösterilir
  (durum sırası: çalışıyor > bekliyor > işçileri izliyor > boşta). "Eve gitti" (away) oturumlar sahnede **yok**; özet şeridinde "+N arşiv".
- Kişiler masalarda **farklı yönlere** dönük oturur (ada düzeni), yan yana dizi değil.
- Durum → davranış:
  | Durum | Sahnede |
  |---|---|
  | müdür working | masasında yazıyor, monitör ışığı yanıp söner |
  | müdür delegating | ayakta, işçilerinin masasına doğru dönük, "…" balonu |
  | müdür waiting | masasında, başının üstünde sarı **"!"** (zıplar) |
  | müdür idle | sandalyede arkasına yaslanmış, monitör sönük |
  | işçi working | masasında yazıyor + araç ikonu balonu (büyüteç/terminal/dünya/kalem/küp) |
  | işçi done | kahve barında/kanepede oturur, elinde kupa |
  | işçi stale | masasında başı önde, "z" |
- Fare kişinin üstüne gelince: ad-ünvan kartı (ünvan, model rozeti, iş, süre). Tıkla → Seviye 3 (o kişinin oturumu).

### Özet şeridi (sorunun asıl cevabı)
Her oturum tek satır kart (en fazla 3 + "+N arşiv"):
`[durum ikonu] Oturum başlığı (kısaltılmış)   ▓▓▓░░ 3/5   👥2`
- Altında ince satır: şu anki adım ya da son özetin ilk satırı.
- Karta tıkla → Seviye 3. Kart üstüne gelince sahnedeki adası vurgulanır.

## Seviye 3 — Oturum detayı
v1'deki kat görünümünün **tek oturum** hali (iyi çalışan kısım korunuyor): başlık, durum etiketi, tam plan listesi, son özet (4–5 satır),
işçi listesi (ünvan, model, iş, süre, araç sayısı, son araç), alt bilgi kutusu. Arka planda ofis sahnesi bulanık/karartılmış durur. "< Geri" Seviye 2'ye.

## Kadro: beyaz yakalı görünüm (chibi oran: baş büyük, 1:2,2)
| Rol | Ünvan | Kıyafet / ayırt edici | Masa eşyası |
|---|---|---|---|
| Müdür (ana oturum) | Kat Müdürü | lacivert takım, kırmızı kravat | çift monitör, kupa "#1" |
| kidemli (Opus) | Baş Mühendis | gri blazer, gözlük, kır saç | 3 monitör |
| uygulayici (Sonnet) | Kıdemli Uygulama Uzmanı | açık mavi gömlek, kolları kıvrık, lacivert kravat | laptop + monitör |
| asset-ustasi (Sonnet) | Piksel ve Poligon Şefi | siyah balıkçı yaka, bere | çizim tableti, ekranda küp |
| test-kosucu (Sonnet) | Baş Kırıcı | beyaz gömlek, turuncu yelek (güvenlik), pano | kronometre, kırmızı/yeşil lamba |
| tarayici (Haiku) | Stajyer Arşivci | açık gri kazak, yaka kartı, küçük boy | dosya yığını |
| diğer (general-purpose, Explore…) | Serbest Araştırmacı | bej trençkot, sırt çantası | kendi laptopu, misafir masası |
Saç/ten rengi kişi kimliğinden (id) **sabit tohumla** seçilir: aynı işçi her açılışta aynı görünür, ofis çeşitli durur.
Model rozeti yaka kartında renk: Opus altın, Sonnet gümüş, Haiku bronz, Fable mor.

## Teknik bütçe ve kabul ölçütleri
- İç çözünürlük 180×270 (pencere 360×540), ortografik kamera, gölgeler kapalı ya da tek yönlü basit; animasyon 10 fps adımlı (pixel-art hissi + az CPU).
- Hedef: CPU ortalama tek çekirdeğin < %8'i, RAM < 250 MB (v1: %3 / 180 MB).
- Okuyucu (`scripts/okuyucu.gd`) ve veri sözleşmesi **değişmez**; görünüm yalnız sözleşmeyi okur.
- Kabul: (1) plaza görüntüsünde 3+ şirket katı tabelasıyla ayırt ediliyor, bekleyen "!" görünüyor;
  (2) ofis görüntüsünde kişiler ada düzeninde, farklı yönlere dönük; çalışan/bitmiş/uyuklayan ayırt ediliyor; beyaz yakalı kıyafetler rol başına farklı;
  (3) özet şeridi 3 oturumu tek satırla gösteriyor; (4) detay ekranı v1 kat görünümü kadar bilgi veriyor; (5) metin okunaklı.

## Sonraya (bu sürümde yok)
Kişilerin ofiste yürümesi (masa ↔ kahve barı geçişi animasyonlu), toplantı odasında "yan oturum" toplantıları, şirket logosu tasarlama, gece temizlikçisi gibi süs.
