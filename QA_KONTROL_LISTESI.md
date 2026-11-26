# Overtime: test uzmanı kontrol listesi (her sürümde zorunlu)

*Kullanıcının dersleri, 2026-11-25. Her QA raporu bu listenin her maddesine ✅ / ❌ / ⚠️ DENENEMEDİ ile cevap verir.*

## A. Kullanıcıyı asla rahatsız etme (en önemli)
1. Pencereli her test yalnız `tools/calistir_v3.ps1` ile koşar (görünmez masaüstü). Gerçek ekranda pencere açılmadı mı? Koşu sırasında ön plan penceresi örneklendi mi (GetForegroundWindow, 100 ms)?
2. Uygulamanın kendisi (exe) çalışırken **odak çalıyor mu?** Şerit, bildirim kartı, sıcak köşe hapı, mod geçişi, veri yenilemesi, ses çalma sırasında ön plan değişiyor mu?
   Bu yalnız gerçek masaüstünde ölçülebilir. Bunun için **kullanıcı onayı** gerekir; "şu an oyunda değilim" denince yapılır. Onay yoksa ⚠️ DENENEMEDİ yaz ve risk olarak öne çıkar.
3. Hep üstte pencereler tam ekran bir uygulamayı alt-tab yapıyor mu? Ölçüm: ön planda tam ekran bir pencere (ör. kenarlıksız tam ekran tarayıcı) varken olay tetikle, ön planın değişmediğini örnekle.
4. Süreçler yalnız kendi PID ağacıyla kapatıldı mı? Ada göre kapatma yok.

## B. Her yerden geri dönüş
5. **Her mod ve her görünümden** plazaya dönüş yolu var mı ve görünür mü? Yollar: Plaza / Ofis / Detay / Şerit / Yalnız bildirim / menü / lejant / isim değiştirme kutusu. Her biri için en az iki yol yaz: görünür düğme + ikinci bir yol (Esc, sağ tık, sıcak köşe, tepsi).
6. Tek yol **tepsi** ise ❌ say. Tepsi görünmez masaüstünde denenemez ve Windows'ta "^" altında gizli kalabilir.
7. Uygulama kapatılıp açılınca son mod geri geliyor. O moddan çıkış yolu ilk açılışta görünüyor mu?

## C. Gerçek ekranda denenemeyenler (her raporda ayrı başlık)
8. Tepsi simgesi ve menüsü, gerçek fare (orta tuş, dokunmatik), hep üstte davranışı, şekilli pencerenin altına tıklama geçişi, görev çubuğu simgesi, ses gerçekten duyuluyor mu.
   Her biri ⚠️ DENENEMEDİ + "kullanıcı şunu denesin: …" adımıyla yazılır.

## D. Anlaşılırlık
9. İlk kez açan biri 5 sn'de bulabiliyor mu: kim bekliyor, hangi proje, hangi iş, nasıl geri dönerim?
10. Görünen metinde markdown kalıntısı, ham araç adı (WebFetch, SubagentHandback), oturum kimliği, eski chat başlığı var mı?
11. Okunurluk: kontrast ≥ 4.5, yazı ≥ 11 px (`tools/qa_olcum_v3.gd`).

## E. Doğruluk
12. Tıklama doğru hedefe gidiyor mu? Aynı adlı ya da aynı klasörlü katlarla, kaydırma, ölçek ve veri yenilemesi sonrasında da denenir.
13. Kaydırma tekerleksiz de yapılabiliyor mu (çubuk, sürükleme, tuşlar)?
14. Gerçek veriyle (OFIS_ORNEK kapalı) ve 0 / 1 / 8+ katla denendi mi?

## F. Kaynak
15. CPU ve RAM her mod için ölçüldü mü (yalnız kendi PID ağacı)?
