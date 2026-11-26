# Overtime: marka (tasarımcı + yapımcı)

*2026-11-25 · Durum: ilk sürüm. Simge uygulanıyor, gerisi karar bekliyor*

## Konum (tek cümle)
**Overtime: AI ekibin senin yerine fazla mesai yaparken, masaüstündeki minik plazadan onları izle.**
İngilizce: *Your AI crew works overtime. Watch them from a tiny tower on your desktop.*

## Kişilik
Sıcak, esprili, kurumsal parodi. "Sevimli ofis" ama işi ciddiye alan. Ses tonu: kısa, rahat, hafif şakacı
("Ofis sakin", "Max işini bitirdi", "Geronimo seni bekliyor"). Teknik jargon yok.

## Logo ve simge
- **Ana işaret:** önden bakışlı, 3 katlı minik bir gökdelen silüeti. En üst pencerelerden biri yanık (sıcak sarı); onun içinde **saat** biçiminde 2 piksellik akrep-yelkovan var, "mesai" vurgusu. Çatıda tek kırmızı anten ışığı.
- **Biçim:** kare simge, köşeleri yuvarlatılmış koyu lacivert zemin (#1E2440), bina açık gri ve camgöbeği, yanık pencere #FFC94A, anten #FF5A5A.
- **Boyutlar:** 16, 24, 32, 48, 64, 128, 256 px. 16–32 px piksel-art (elle ızgara), 64+ px aynı tasarım 2×/4× büyütülmüş, nearest.
- **Kullanım yerleri:**
  - pencere ve görev çubuğu simgesi: `application/config/icon` + `windows_native_icon` .ico; Godot simgesini çalışırken değiştirir
  - tepsi simgesi
  - exe dosya simgesi: rcedit gerekir. Kurulu değil, indirmek kullanıcı onayı ister; şimdilik çalışırken görünen simge yeter
  - bildirim kartının köşesi
  - çatı neonu
- **Yazı işareti:** "OVERTIME", Nunito 900, harf aralığı +6 %, büyük harf. Neon sürümü pembe-mor parıltılı.

## Renkler
| Ad | Hex | Kullanım |
|---|---|---|
| Gece Lacivert | #1E2440 | simge zemini, koyu plakalar |
| Mesai Sarısı | #FFC94A | yanık pencere, "seni bekliyor", vurgu |
| Cam | #7FD8E8 | bina camı, bilgi |
| Neon Pembe | #FF6FB5 | çatı neonu, marka parıltısı |
| Anten Kırmızı | #FF5A5A | anten, uyarı |
Durum renkleri (yeşil/camgöbeği/sarı/gri/turuncu) `Yazi.DURUM`'da kalır, marka renkleriyle karışmaz.

## Ses kimliği
"Seni bekliyor" çanı markanın imza sesidir: 3 notalı, sıcak. Diğer sesler onun akrabası.
Kullanıcı ilk duyduğunda yorum yapacak; beğenmezse değiştirilir.

## Yapımcı notu (ürün olursa)
- **Ad çakışması:** "Overtime" adını taşıyan zaman takip ve mesai uygulamaları var (genel kelime).
  Kişisel kullanımda sorun yok. Ürün olursa "Overtime Plaza" ya da "Overtime: AI Office" gibi ayırt edici bir ad + marka araştırması (TÜRKPATENT/EUIPO/USPTO) gerekir. Araştırma ücretli değil, ama hukuki teyit müşavir/avukat işi.
- **Anthropic/Claude adı ve logosu** markada, simgede ve mağaza sayfasında kullanılmaz. Açıklamada "Claude Code için" denebilir (uyumluluk belirtme), "resmî" izlenimi verilmez.
- **Karar kapısı** (FIKIR_VE_ARASTIRMA §3 ile aynı): kullanıcı 2 hafta her gün kullanırsa → 30 sn klip → ilgi varsa açık kaynak / itch.io. Marka işi o kapıya kadar bu sayfa kadar kalır; para harcanmaz.

## Bu turda uygulanan
Kodla üretilmiş 16–256 px simge → `brand/` (png + .ico). Godot proje simgesi ve Windows simgesi olarak ayarlanır. Tepsi ve bildirim kartı aynı simgeyi kullanır.
