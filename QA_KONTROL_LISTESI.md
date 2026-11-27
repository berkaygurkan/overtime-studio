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

## G. Test betiği adları (v10.5 D5)
Eski `ekran_goruntusu_<sürüm>.gd` adları `kilitli_calistir.ps1`/`calistir_v3.ps1` içinde otomatik çevrilir (eşleme: `tools/test_adlari.ps1`). Görüntü dosya adları (shots/v95a_*.png vb.) değişmedi.

| Eski | Yeni |
|---|---|
| ekran_goruntusu_v9d | ekran_plaza_gorunum |
| ekran_goruntusu_v95a | ekran_plaza_cila |
| ekran_goruntusu_v101a | ekran_plaza_direktor |
| ekran_goruntusu_v104b | ekran_plaza_saglik |
| ekran_goruntusu_v101b | ekran_ofis_direktor |
| ekran_goruntusu_v102c | ekran_ofis_zincir |
| ekran_goruntusu_v96b | ekran_ofis_duzenle |
| ekran_goruntusu_v95b | ekran_detay_metin |
| ekran_goruntusu_v102a | ekran_detay_rol |
| ekran_goruntusu_v102b | ekran_detay_zincir |
| ekran_goruntusu_v94 | ekran_detay_cevap |
| ekran_goruntusu_v95c | ekran_serit_cila |
| ekran_goruntusu_v7 | ekran_serit_gezinme |
| ekran_goruntusu_v8 | ekran_pano_puantaj |
| ekran_goruntusu_v103a | ekran_pano_token |
| ekran_goruntusu_v8b | ekran_bildirim_olay |
| ekran_goruntusu_v962 | ekran_bildirim_tikla |
| ekran_goruntusu_v96a | ekran_menu_duzenle |
| ekran_goruntusu_v6 | ekran_menu_dugme |
| ekran_goruntusu_v104a | ekran_menu_hook |
