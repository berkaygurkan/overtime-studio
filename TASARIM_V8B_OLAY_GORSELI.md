# Overtime v8b: Bildirim anı görünür olsun (tasarımcı kararı)

*2026-11-25 · Kaynak: kullanıcı geri bildirimi · Durum: taslak, B işçisinden (v8 arayüz) sonra uygulanacak*

## Gözlem → sorun → karar
| Kullanıcı dedi | Altta yatan sorun | Karar |
|---|---|---|
| Plaza açıkken ses geliyor ama plazada hareket yok | Ses ile görüntü arasında bağ yok. Köşedeki kart plazadan uzakta kalıyor ya da gözden kaçıyor. "Kim, ne oldu?" sorusu cevapsız. | Olay **plazanın üstünde** canlanır: doğru katta yanıp sönme, balon, rozet. |
| Şeritte biten iş farklı renkte yanıp sönsün, bir süre öyle kalsın | Şerit olayı 8 sn yazıp geçiyor. Ekrana o an bakmayan kaçırıyor. | Olay rengi ve yanıp sönme, ardından **kalıcı rozet**. bekliyor için rozet durum düzelene kadar, bitti için 60 sn kalır. |

Bağlı olduğu sütun: "bir bakışta anla" (TASARIM_V5): kim bekliyor, hangi proje, ne oldu.

## Olay renk dili (her yerde aynı: plaza, şerit, kart)
| Olay | Renk | Simge | Metin |
|---|---|---|---|
| bekliyor | kehribar `#F5B83D` | ⏳ / "!" | "Seni bekliyor" |
| bitti | yeşil `#4CC38A` | ✓ | "İş tamam" |
| gun_sonu / rekor | mor `#A78BFA` | ★ | "Günün özeti" / "Yeni rekor" |

Renk tek başına bilgi taşımaz; simge ve metin her zaman yanındadır (renk körlüğü).

## 1. Plaza modu
1. **Yanıp sönme.** Olayın şirket katı 3 kez yanıp söner: 0,35 sn açık, 0,35 sn kapalı. Katın pencereleri ve kenarı olay rengine boyanır.
2. **Balon.** Katın yanında 2B yazı katmanında bir balon çıkar ve 10 sn kalır. Metin: "Geronimo · Seni bekliyor: <soru, ≤60 harf>" ya da "Max'in işi bitti: <recap ilk cümlesi>". Balon binanın dışına taşmaz. Gerekirse yukarı ya da aşağı kayar. Okunurluk kuralları geçerlidir: kontrast ≥ 4.5, yazı ≥ 11 px.
3. **Kalıcı rozet.** Balon kapanınca katın kenarında küçük rozet kalır: kehribar "!" ya da yeşil "✓".
   - bekliyor rozeti, müdür artık waiting olmayana kadar ya da Boşver denene kadar kalır. Her 4 sn'de bir hafif nabız atar.
   - bitti rozeti 60 sn kalır ya da kullanıcı katın üstüne gelince/tıklayınca "görüldü" sayılıp söner.
4. **Müdür figürü.** bekliyor olayında müdür ofis içinde el sallar. bitti olayında kısa bir "zıplama" yapar. Ofis görünümü açıksa yalnız bu oynar.
5. **Kart.** Plaza ekranda görünürken köşedeki bildirim kartı **gösterilmez**; balon onun yerini alır, ses aynen çalar. Plaza küçültülmüşse ya da ekran dışındaysa kart eskisi gibi çıkar. **Kullanıcı onayladı (2026-11-25).**
6. **Performans.** Yanıp sönme 3 sn sürer. Sonra çizim yalnız rozet nabzında yenilenir (≤ 5 fps). Boşta uyku kuralı korunur.

## 2. Şerit modu
1. Olay gelince şerit o oturuma geçer, mevcut davranışta olduğu gibi.
2. **Yanıp sönme.** Bütün hap arka planı 3 kez olay rengiyle yanıp söner: 0,35 / 0,35 sn, yüksek kontrastla. Yazı rengi kontrastı korur: kehribar ve yeşil üstüne koyu yazı.
3. **Kalıcı rozet.** Ardından sol blok olay rengine geçer. Simge ve kısa etiket yazılır: "⏳ BEKLİYOR" / "✓ BİTTİ".
   - bekliyor: müdür waiting olduğu sürece rozet kalır. Döngüde bu oturum öncelikli kalır ve diğer oturumlar arasında daha sık görünür (her 2 dönüşte bir). 4 sn'de bir hafif nabız atar.
   - bitti: 60 sn kalır, sonra normal şirket rengine döner.
4. **Birden çok olay.** Sağ uçta küçük sayaçlar görünür: "⏳2  ✓1". Sıra şöyledir: önce bekliyor, sonra en yeni bitti.
5. Şerit tıklama geçirir, bu yüzden "görüldü" için tıklama yok. Rozet süre dolunca ya da durum değişince söner.

## 3. Yalnız bildirim modu
Değişiklik yok. Kart kenarı ve köşe simgesi olay renginde olur, böylece renk dili tutarlı kalır.

## Kabul ölçütleri (test uzmanı)
Ortam: gizli masaüstü (`tools/calistir_v3.ps1`). Olaylar zorlanır: test kancasıyla `bekliyor` ve `bitti` olayı ile sahte saat.

**Plaza**
- t = 0,2 sn ve t = 0,9 sn karelerinde olay katının dikdörtgeninde olay renginin baskın olduğu görülür. t = 0,55 sn karesinde baskın değildir; yani yanıp sönme ölçülür.
- Balon metni doğrudur: doğru ad ve doğru kat.
- Balon 10 sn sonra kapanmış, rozet görünür durumdadır.
- bekliyor rozeti, sahte saatle 5 dk sonra da duruyor. Müdür waiting'den çıkınca rozet söner.
- bitti rozeti 60 sn sonra söner. Kat üstüne gelince de söner.
- Plaza görünürken köşe kartı açılmaz; ses sayacı yine de 1 artar.

**Şerit**
- Yanıp sönme karelerinde arka plan rengi olay rengi ile normal renk arasında değişir.
- 10 sn sonra sol blok olay rengindedir ve etiket görünür. bitti için 61. sn'de normale döner. bekliyor durum değişene kadar kalır.
- Sayaç metni "⏳2 ✓1" senaryosunda doğrudur.

**Genel**
- Ön plan penceresi değişmez: GetForegroundWindow 100 ms örneklenir.
- Okunurluk: kontrast ≥ 4.5, yazı ≥ 11 px.
- CPU: yanıp sönme bittikten sonra v8 ölçümünün en çok %10 üstünde.
- Eski testler (v4/v6/v7/v8) geçmeye devam eder.
