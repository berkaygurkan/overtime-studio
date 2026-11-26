# Overtime: "Mesai Defteri" (kişisel çalışma verisi), tasarım taslağı

*2026-11-25 · Kullanıcının fikri · Durum: **onaylandı, v7'den sonraki tur** (mesai defteri + ofis yoğunluğu)*

## Fikir
"Bugün kaç dakika çalıştık, ekip kaç saat overtime yaptı?" Bu bilgiler zaten diskteki transcript zaman damgalarında var. Token harcanmaz, internete hiçbir şey gitmez.

**Fizibilite ölçümü (2026-11-25, gün başından ~03:30'a kadar, gerçek veri):**
- senin mesajın: 50
- senin aktif süren: ~1,8 sa (mesajlar arası boşluk 10 dk'dan azsa aktif sayıldı)
- ana oturumların çalışma süresi: ~4,3 sa (duvar saati; eşzamanlı oturumlar birleşik)
- işçi sayısı 44, işçilerin toplam çalışma süresi ~13,9 adam-saat
→ "Sen 1,8 saat çalıştın, ekibin 13,9 saat mesai yaptı." Ürünün adıyla birebir örtüşen, esprili bir özet.

## Ölçüler (tanımlar)
| Ölçü | Tanım |
|---|---|
| **Senin süren** | Gerçek kullanıcı mesajlarının zaman damgaları; aradaki boşluk < 10 dk ise aktif sayılır |
| **Ekip süresi (adam-saat)** | Her ana oturum turunun süresi + her işçinin (ilk–son satır) süresi, **toplanarak** (paralel çalışma çarpan olur) |
| **Overtime** | Ekip süresi − senin süren. Ayrıca "sen yokken": senin aktif olmadığın aralıklarda geçen ekip süresi |
| **Gece mesaisi** | 22:00–08:00 arası ekip süresi |
| Görev | biten işçi sayısı, biten plan adımı, kapanan tur |
| Şirket başına | yukarıdakilerin şirket dağılımı |
| Çalışan başına | Max, Iris, Otto… kaç görev, kaç saat (kariyer kartıyla aynı veri) |
| (isteğe bağlı) Değer | transcript'teki `cost-state.totalCostUSD`: API karşılığı "bu iş API'de ~$X ederdi". Abonelikte gerçek harcama değildir, öyle etiketlenir |

## Nerede görünür
- **Lobi panosu ("Puantaj"):** bugün · bu hafta · bu ay; büyük rakamla "Ekip bugün 13,9 sa overtime yaptı".
- **Gün sonu bildirimi** (ilk etkinlik yokluğundan sonra ya da 23:00'te, isteğe bağlı): "Günün özeti: sen 1,8 sa, ekip 13,9 sa · 44 görev · en çalışkan: Max".
- **Haftalık kart:** 7 günlük çubuk grafik (sen ve ekip), en verimli gün, şirket dağılımı.
- **Şerit** sakinken: "☕ Ofis sakin · bugün ekip 13,9 sa mesai yaptı".
- **Çalışan kariyer kartı:** kişi başına saat ve görev.

## Ofis yoğunluğu ("haldır huldur" göstergesi), kullanıcının fikri
**Yoğunluk puanı (0–100, anlık):** son 2 dk'daki etkinlikten hesaplanır.
- etkin müdür sayısı × 15
- çalışan işçi × 10
- dakikadaki araç çağrısı × 2
- bekleyen × 5 (stres)

Puan yumuşatılır; ani sıçrama ve düşüşler 30 sn'de oturur. Şirket başına ve bütün plaza için ayrı hesaplanır.

| Seviye | Puan | Plaza | Ofis içi | Şerit |
|---|---|---|---|---|
| **Sakin** | 0–10 | Işıklar loş, bir iki pencere yanık; temizlikçi robot koridorda geziyor; çatıda kuş | Herkes kanepede ya da kahve barında, yavaş nefes animasyonu | "☕ sakin" |
| **Normal** | 10–40 | Çalışan katlar yanık | Masada yazma, ara sıra biri su sebiline yürür | normal |
| **Yoğun** | 40–75 | Katlardan klavye "tık tık" piksel parçacıkları; asansör sürekli iniş çıkış | Yazma animasyonu hızlanır, kâğıtlar uçuşur, kahve kupaları masada birikir | şirket rengi hafif nabız atar |
| **Haldır huldur** | 75+ | Binanın yanında "BUSY!" neon tabelası yanıp söner; çatıda anten hızlı yanıp söner; pencerelerden ter damlası/buhar; pizza kuryesi lobiye gelir 🍕 | Koşturan stajyer (Pip) masalar arasında dosya taşır, müdür ayakta beyaz tahtaya çizer, telefonlar çalar (görsel) | 🔥 ikonu, "haldır huldur: 5 iş aynı anda" |
- **Gece mesaisi** (22:00–08:00 ve yoğunluk > 10): masa lambaları yanık, birinin başında uyku "z", kahve makinesi buhar çıkarır.
- **Rekor anı:** günün en yoğun anı geçilince küçük konfeti + bildirim "Yeni rekor: 7 iş aynı anda!" (ses yok, isteğe bağlı).
- **Puantaj panosunda** gün boyu yoğunluk eğrisi (sparkline); "en yoğun saat: 02:00–03:00".
- Performans kuralı: süs animasyonları 5 fps sınırında kalır. Şerit ve bildirim modunda yalnız ikon ve renk nabzı değişir, 3B yok.

## Veri ve gizlilik
- Kaynak yalnız `~/.claude/projects` (salt okunur). Günlük özetler `user://puantaj/2026-11-25.json` dosyalarına yazılır (küçük). Ham konuşma içeriği kopyalanmaz, yalnız sayılar ve şirket/çalışan adları tutulur.
- Geçmiş: transcript'ler durdukça (bu makinede 2026-11-17'den beri) geriye dönük hesaplanabilir. İlk açılışta bir kez taranır, sonra yalnız yeni satırlar işlenir.
- Dışa aktarma: "CSV olarak kaydet" (kullanıcı isterse).
- Hiçbir şey internete gitmez.

## Riskler
- Süre tahmini yaklaşık: boşluk eşiği kullanıcının okuma süresini kaçırabilir. Eşik ayarlanabilir olmalı, ekranda "≈" ile gösterilmeli.
- Transcript biçimi değişirse okuyucu (tek adaptör) düzeltilir.
- Claude Code eski transcript'leri silerse (temizlik ayarı) geçmiş kaybolur; `user://puantaj/` özetleri bu yüzden kalıcı tutulur.
