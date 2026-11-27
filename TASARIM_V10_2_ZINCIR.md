# v10.2 "Üretim zinciri" — görünüm şartnamesi

Soru: **kim kimin altında çalışıyor, kim bekliyor?** Fluff Frenzy düzeni: direktör (Fable) → şerit yöneticileri (Opus) → işçiler (subagent).
Veri: `VERI_SOZLESMESI.md` "v10.2" (`ust`, `ust_mid`, `ust_baslik`, `kok`, `derinlik`, `rutbe`, `serit`, `serit_kaynak`) + `scripts/zincir.gd` (`cocuklar`, `arsivde_mi`, `ozet`, `yol`).
Kural: yeni süs/animasyon yok; mevcut kâğıt, çip, plaka, kayma bileşenleri kullanılır. Yazı ≥ 11 px, kontrast ≥ 4,5. Yeni metin `Dil.t()` + EN.

## 1. Ad: rol birincil (Isimler)
- `m["kisi_ad"]` = eski ad ("Geronimo #2"); görünüş tohumu, kariyer, puantaj, isim kayıtları **kisi_ad** kullanır (kişi değişmez).
- `m["ad"]` = birincil etiket:
  - rutbe `direktor` → "★ Direktör" (EN "★ Director")
  - rutbe `serit` + serit dolu → "<Harf> · <serit>" ör. "A · Oynanış". Harf: kattaki şerit müdürleri `sira` artan → A, B, C… (`m["serit_harf"]`).
  - rutbe boş, serit dolu → "<serit>"
  - serit boş → kisi_ad (eskisi gibi).
- `m["rol"]`: direktör "Stüdyo Direktörü"; şerit "Şerit yöneticisi" (EN "Lane manager"); diğer eskisi gibi.
- İkincil gösterim (detay başlığı altı, hover kartı): "Geronimo · Şerit yöneticisi".
- Müdür sağ tık menüsüne **"Rolü değiştir…"**: mevcut isim kutusu yeniden kullanılır, ön dolu = serit; Tamam → `Okuyucu.serit_kaydet(local_id, metin)` (kişisel katman), boş = otomatiğe dön. local_id yoksa öğe pasif.

## 2. Detay kartı
- Başlık altına tek satır: **"Bağlı: ★ Direktör"** (üstün `ad`'ı; üst başka kattaysa "Bağlı: <kat> · <ad>"). Üst veride yoksa (`ust_mid` boş): "Bağlı: <ust_baslik>" gri (#6b6b6b üstü kâğıt, ≥ 4,5), tıklanmaz. Tıklanırsa üstün detayı açılır.
- Kartın altına **"ALT OTURUMLAR · N"** başlığı (işçi listesi başlığıyla aynı stil) ve en çok 6 satır: durum hapı · `ad` · yaş (bekliyorsa `Bekleme.yas_metni`, değilse son etkinlik yaşı). Arşivdekiler soluk (alfa 0,55 yerine gri yazı; kontrast korunur). Sıra: etkin önce, sonra son etkin. Fazlası: "+N daha · Ekip ağacı" (tıkla → Ekip ağacı).
- Satıra tıkla → o oturumun detayı. Ölçüt: direktör detayından iki tıkla bir işçi görünür (direktör → şerit satırı → şerit detayındaki işçi listesi).

## 3. Ofis (sahne_ofis)
- Masa sırası rütbeye göre: direktör köşe ofisi (v10.1, değişmez) → şerit yöneticileri harf sırasıyla ön sıra → diğer görünür müdürler. İşçiler kendi müdürünün masasında (mevcut davranış).
- `Zincir.arsivde_mi` olan müdürlere masa verilmez. Kat zemininde, kapıya yakın tek 2B satır: **"arşiv · N"** (Yazi, 12 px, mevcut plaka stili). Tıkla → Ekip ağacı.
- Masa levhası `ad` gösterir (rol birincil).

## 4. Plaza (sahne_plaza)
- Kat plakasında, ad plakasının sağında zincir çipi: **"★1 ▸ 3 ▸ 7"** = direktör sayısı ▸ şerit sayısı ▸ çalışan işçi (`Zincir.ozet`). ★ vektör çizilir (Nunito'da yok). Katta direktör de şerit de yoksa çip yok. Sığmazsa çip önce, ad plakası mevcut kesme kuralıyla.
- Bekleme rozeti kimde beklediğini söyler: "⏳ 14 dk · A" (en eski bekleyenin `serit_harf`'i; harf yoksa `ad`'ın ilk sözcüğü, ≤ 8 karakter).
- Plaza düğmesi **"Ekip"** (mevcut düğme stili; Mesai Defteri düğmesinin yanında) → üzerinde olunan/seçili kat için Ekip ağacı; kat seçili değilse direktörü olan ilk kat, yoksa ilk kat.

## 5. Şerit modu
- Müdür satırı: "★ → A Oynanış: <guncel_is>"; işçi satırı: "★ → A Oynanış → Ada: <işçi desc>". Yol `Zincir.yol` ile; katta olmayan halka atlanır; direktör "★" tek simge. Rütbesiz müdürde yol yok (eskisi gibi).
- Bekleyen varsa: "⏳ 14 dk · A Oynanış". Sığmazsa mevcut kayma kuralı; kesme yok.

## 6. Ekip ağacı kâğıt kartı (yeni, `scripts/ekip_agaci.gd`)
- 420×660, kaydırmasız; detay kartıyla aynı kâğıt dili (renk, kenar, kapatma).
- Başlık "EKİP AĞACI" + alt satır kat adı. Ağaç: seviye 0 direktör(ler) → 1 şerit yöneticileri ve diğer görünür müdürler (üstüne göre) → 2 işçiler (working + son 3 saatte biten) ve alt müdürler. Girinti 18 px, 1 px bağ çizgisi. Düğüm satırı 22 px: durum hapı · ad · yaş. Token payı v10.3'te (yer ayrılmaz).
- En çok 15 düğüm satırı + "+N daha"; altta "arşiv · N" satırı (tıkla → arşiv listesi aynı kartta düz liste olarak, geri ok ile döner).
- Düğüme tıkla → detay. Açılış: plaza "Ekip" düğmesi, müdür sağ tık "Ekip ağacı", tepsi menüsü "Ekip ağacı".
