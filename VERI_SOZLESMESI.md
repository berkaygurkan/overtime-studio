# Veri sözleşmesi — okuyucu → görünüm

## v11 — çok sağlayıcılı oturumlar

`scripts/coklu_okuyucu.gd`, sağlayıcı adaptörlerinin çıktısını mevcut kat modelinde birleştirir. Müdürde ek alanlar:

- `provider`: `claude | codex | opencode | antigravity`
- `native_id`: sağlayıcının oturum kimliği
- `id`: global kimlik. Claude eski kimliğini korur; diğerleri `provider:native_id` kullanır.
- `esleme_anahtari`: kalıcı kat eşlemesi. Claude ilk 8 karakteri korur; diğerleri tam global kimlik.
- `durum_guveni`: `kesin | tahmini`. Antigravity metadata durumu `tahmini`dir.
- `destek`: Antigravity için `temel`; tam oturum/işçi izleme olmadığını belirtir.
- `hedef`: `{acilabilir, cevap_verilebilir, strateji, url|komut, args, otomatik_yapistir}`.
  Komutlar yalnız uygulamanın sahibi olduğu stratejilerle çalışır; oturum içeriğinden komut okunmaz.

İşçi `id` değerleri sağlayıcı ve ebeveyn oturumla birlikte benzersizdir. Puantaj, adaptörlerin ürettiği normalize zaman kayıtlarını da kullanır; Antigravity metadata tek zaman damgası olduğu için süre üretmez.
Codex, OpenCode ve Antigravity canlı oturumlar/Puantaj kayıtları için son 30 günü tarar; Claude mevcut 48 saat/alt proje 30 gün pencerelerini korur.

`scripts/okuyucu.gd` (class_name `Okuyucu`) her ~2 sn `tara() -> Dictionary` döndürür. Görünüm yalnız bu sözlüğü okur;
`~/.claude` dosyalarına doğrudan dokunmaz. Örnek: `tests/fixtures/ornek_model.json`.

```
{
  "now": 1795600000.0,                 # unix sn
  "floors": [                          # son 48 saatte etkin projeler, en son etkin olan ilk
    {
      "key": "Fluff Frenzy",             # = kat/şirket adı, BENZERSİZ (v7; eskiden transcript klasörüydü)
      "name": "Fluff Frenzy",            # şirket adı (v9b: İÇERİĞE göre, aşağıdaki "Şirket ataması"); klasöre bağlı değil
      "path": "C:/Users/pc/oyun/pelus",
      "last_active": 1795599990.0,           # son GERÇEK mesaj satırının zaman damgası (v7: dosya mtime DEĞİL)
      "lit": true,                     # herhangi bir müdür/işçi working ya da waiting
      "grup": "",                      # v9b: grup (ana şirket adı). Grupsuz kat: "". Ana kat ve alt proje katı AYNI değeri taşır ("Başka")
      "alt_odalar": [],                # v9b: YALNIZ grup ana katında (ör. Başka). Katlanmış alt projeler: [{"ad":"Uğrak","oturum_sayisi":6,"son_etkinlik":1795000000.0}]
      "managers": [                    # ana oturumlar (durum önceliği, sonra son etkin; en fazla 30)
        {
          "id": "ddf0d5ae-...",
          "title": "Fluff Frenzy yapımcı: pazarlama araştırması + roadmap",
          "state": "working",          # working | delegating | waiting | idle | away
          "last_active": 1795599990.0,           # son GERÇEK mesaj satırının zaman damgası (v7: dosya mtime DEĞİL)
          "plan": [{"content": "Steam takvimini araştır", "status": "completed"}, ...],  # son görev listesi, yoksa []
          "plan_done": 2, "plan_total": 4,
          "current_step": "Roadmap'i yaz",  # in_progress adımı ya da ""
          "recap": "…",                # son wrap_up özeti ya da ""
          "last_text": "…",            # son asistan metninin ilk ~240 karakteri
          "title": "…",                # chat başlığı (BİLGİ: eskiyebilir; görünen iş metni guncel_is)
          "guncel_is": "…",            # şu an ne yapıyor: soru → in_progress adım → geçerli recap ilk cümle → "Son: <son biten adım>" → title. Ham kullanıcı mesajı YOK; markdown'dan arındırılmış
          "soru": "",                  # son wrap_up ask (yalnız son insan isteğinden sonra geldiyse), yoksa ""
          "surum": "v78",              # son istek/plan/geçerli recap'teki en büyük vNN; yoksa başlıktaki; yoksa ""
          "last_tool": "Bash",         # müdürün son aracı
          "tur_bitti": true,           # son tur end_turn ile bitti
          "son_tur_kaynak": "insan",   # insan | gorev (task-notification / peer / alt ajan teslimi / v10.5.1: turnOrigin "host_synthetic" = "başlattığın oturum tur bitirdi" olayı)
          "son_tur_wrapup": false,     # son turda wrap_up çağrıldı mı
          "son_tur_soru": "",          # son turun wrap_up ask'i
          "son_tur_metin_soru": "",    # wrap_up'sız biten turun son cümlesi soruysa ("?" ya da v10.5.1 örtük kalıp: "istersen … söyle", "let me know if" …), yoksa ""
          "bekleyen_arac": false,      # sonucu gelmemiş tool_use var (uzun komut) → state working; 3 saatten eskiyse false
          "bekleyen_arac_ad": "", "bekleyen_arac_ts": 0.0,
          "arka_plan": false,          # müdürün arka plan komutu (run_in_background / Monitor) bildirimi gelmeden sürüyor (en çok ISCI_ARKA_ESKI)
          "arka_ts": 0.0,              # v10.6: arka_plan iken arka plan komutunun başlangıcı (en son başlayan), yoksa 0 → "sürüyor · N dk" (Bekleme.suruyor_ts)
          "ad": "Geronimo #2", "rol": "Müdür (2. masa)", "sira": 2,   # Isimler.isle ekler
          "alt_oda": "Uğrak",          # v9b: YALNIZ katlanmış alt projeden ana kata taşınan oturumda; yoksa alan hiç yok
          "workers": [                 # bu oturumun subagent'ları; çalışanlar + son 3 saatte bitenler (en fazla 6)
            {
              "id": "a30752d5c8a9abfb8",
              "type": "uygulayici",    # agentType: asset-ustasi | uygulayici | test-kosucu | tarayici | kidemli |
                                       #   general-purpose | Explore | Plan | web-fetch | claude-code-guide | <bilinmeyen>
              "desc": "Steam takvim/kurallar araştırması",
              "model": "sonnet",       # opus | sonnet | haiku | fable | "" 
              "state": "working",      # working | done | stale
              "started": 1795599000.0,
              "last_active": 1795599980.0,
              "tool_count": 14,
              "last_tool": "WebSearch" # son araç adı ya da ""
            }
          ]
        }
      ]
    }
  ]
}
```

## Durum anlamları (görünüm bunlara göre animasyon seçer)
| state | anlam | görünüm |
|---|---|---|
| manager `working` | müdür şu an çalışıyor | masasında yazıyor, kat ışığı yanık |
| manager `delegating` | turu bitti ama işçileri hâlâ çalışıyor | müdür ayakta işçileri izliyor, "…" balonu |
| manager `waiting` | turu bitti, **senden cevap bekliyor** | kapıda sarı **"!"** balonu (zıplar) |
| manager `idle` | 30 dk+ sessiz, bekleyen yok | oturuyor, sönük |
| manager `away` | 6 saat+ sessiz | oda karanlık, müdür yok |
| worker `working` | işçi çalışıyor | masada yazıyor, araç ikonu |
| worker `done` | bitti | kahve kupası, masada rahat |
| worker `stale` | bitmedi ama 5 dk+ yazmıyor | uyukluyor "z" |

## v9b: şirket haritası (içeriğe göre atama, gruplar, katlama)
Her ayar `res://ayarlar.json`'dadır (kesin adlar gelince yalnız bu dosya değişir): `kat_adlari` (klasör -> kat), `sirketler` (anahtar kelimeler), `gruplar`,
`katla_gun`, `oturum_sirket` (elle eşleme), `yeniden_adlandir` (Merkez -> Ortak Ofis, `Isimler` ilk açılışta bir kez taşır).

**Şirket ataması** (`Okuyucu.sirket_coz`; Puantaj aynı sinyalleri `sirket_icerik` ile kullanır, ilk eşleşen kazanır):
1. `oturum_sirket` (oturum kimliği öneki)  2. başlık  3. son istek + güncel iş (Puantaj'da: son wrap_up sorusu + recap)  4. oturumdaki ilk insan isteği (ilk ~400 karakter)
5. cwd yol parçaları sondan başa `kat_adlari`'nda (`.../market-suite/frontend` -> MarketSuite; anahtar "/" içerirse yol sonu eşleşmesi: `oyun/oyun` -> Makine)  6. klasörün son adı.
Anahtar kelimeler kelime başında eşleşir. Düz "başka/baska", "ofis", "randevu", "v7", "patch", "tess" anahtar DEĞİL (Türkçe sözcük / yanlış eşleşme). Kat adları:
Başka (baska-site/account/sunum), Uğrak (uğrak, baska-randevu), Serbest Masa (atlas, gezirota; geçici ad), Ortak Ofis (eski Merkez; geçici ad; game-tester, Starlace),
Chalk & Felt (bilardo/snooker; eski geçici ad Oyun Salonu), Overtime Studio, Fluff Frenzy, MarketSuite, Makine.

**Gruplar ve katlama** (`gruplar {"Başka": ["Uğrak"]}`): alt proje son `katla_gun` (7) günde etkinlik göstermediyse (son GERÇEK mesaj zamanı) ayrı kat olarak dönmez:
48 saat içindeki oturumları ana katın `managers`'ına taşınır (her birinde `alt_oda`), ana katın `alt_odalar`'ına {ad, oturum_sayisi, son_etkinlik} eklenir
(oturum_sayisi: son 30 gündeki tüm alt proje oturumları). Yeniden etkinlik olunca alt kat geri gelir. Alt proje etkinken ama 48 saatten sessizse, katla_gun penceresindeki oturumlarla kat kalır.
Taşınacak görünür oturum yoksa ve ana kat da yoksa kat açılmaz (alt_odalar görünmez). `tara()` 48 saat penceresini yalnız alt proje klasörlerinde (adı `kat_adlari`'nda alt projeye giden anahtarı içeren) 30 güne uzatır.
**Kat sırası:** son etkinliğe göre; grup üyeleri bitişik, grup bloğu en yeni üyesinin yerinde, ana kat önce, altlar hemen altında.
Puantaj şirket dağılımı katlama yapmaz (Uğrak ayrı kalır); kat adları aynıdır.

**Oturum kilidi:** bir oturumun içerik eşleşmesi (elle eşleme, başlık, son istek/güncel iş, ilk istek) ilk bulunduğunda bellekte kilitlenir; `guncel_is` sonradan değişse de kat aynı kalır.
Başlık değişirse ya da eşleme ayarı (\`Okuyucu._esleme_imzasi\`) değişirse yeniden çözülür. Eşleşme yoksa cwd'den çözülür (kilitlenmez). Puantaj aynı sinyalleri kullanır, sonuç aynıdır (testli).
**Gizli klasörler** (\`ayarlar.json\` → \`gizli_klasorler\`, glob desenleri, örn. \`["scratch-*"]\`; cwd yol parçalarına uygulanır): bu oturumlar \`floors\`'ta yoktur (plaza/şerit/bildirim görmez);
Puantaj "sen" süresine sayar, şirket dağılımında \`Okuyucu.GIZLI_AD\` = "Diğer" gösterir.
**Müdür numarası kat değişince:** \`user://ofis_ayarlar.json\` → \`mudur_kat {oturum_id: kat}\`; oturum başka kata geçince \`mudur_sira\` o katta yeniden hesaplanır. Kat kaydı hiç yokken (ilk açılış geçişi)
boşluklu numaralı katlar 1..k sıkıştırılır (sıra korunur) ve kayıt yazılır. Merkez -> Ortak Ofis adı geçişi \`mudur_kat\` değerlerini de taşır (numara korunur).

## v9.2: proje klasöründen salt okunan dosyalar (otomatik proje adı, logo)
Okuyucu, şirketin **proje klasörüne** de BAKAR; yine YALNIZ OKUR (hiçbir dosya yazılmaz/silinmez; logo önbelleği `user://logolar` ya da test modunda `%TEMP%` altındadır). `~/.claude/projects` salt okunur kalır.
- **Proje klasörü** (`Okuyucu.proje_klasoru_bul`, kat alanı `klasor`): `ayarlar.json` → `proje_klasoru {şirket: yol}` yoksa şirkete düşen oturumların en sık görülen cwd'si (worktree/alt klasörler üst projeye katlanmış hâli),
  en az %70 payla. Grup ana şirketleri (`gruplar` anahtarı: Başka) ve pay %70'in altında kalanlar "belirsiz": `klasor` = "". Otomatik ADLANDIRMA için ayrıca birden çok `kat_adlari` anahtarı olan şirketler (Serbest Masa, Uğrak) belirsiz sayılır; logo için sayılmaz.
- **Ad kaynakları** (`ProjeKimlik.ad_oku`, ilk bulunan): `project.godot` → `config/name`; `CLAUDE.md` ilk `# ` başlığı YALNIZ "(eski …" / "(formerly …" kalıbı varsa (ör. `# Chalk & Felt (eski çalışma adı: …)` -> "Chalk & Felt");
  `package.json` → `displayName` (`name` DEĞİL). Dosya başına yalnız ilk 4 KB (CLAUDE.md) okunur. Klasör başına 5 dk önbellek; üç dosyanın mtime imzası değişirse hemen yeniden okunur.
- **Kural** (`ProjeKimlik.ad_uygun`): bulunan ad ≠ şirket adı ve biri ötekini (büyük/küçük harf duyarsız) içermiyorsa şirket yeniden adlandırılır ("Overtime" ⊂ "Overtime Studio" -> değişmez).
  `ad_sabit [şirket…]` bu şirketleri hariç tutar; belirsiz klasörlü şirketler otomatik adlandırılmaz. Yeni ad zaten başka bir katın adıysa yeniden adlandırılmaz.
- **Yeniden adlandırma** (`Okuyucu._yeniden_adlandir`, `Okuyucu.dinamik_adlar {eski: yeni}`, her yapılışta `son_yeniden`): okuyucu içi `kat_adlari` değerleri, `sirketler` anahtarı (eski ve yeni ad anahtar sözcük olur), `oturum_sirket`, `gruplar`, `proje_klasoru`;
  kullanıcı katmanı `Isimler.tasi(eski, yeni)`: bellekte ve `user://ofis_ayarlar.json`'da `isimler.mudur`, `havuz_atama`, `mudur_kat` (müdür adı ve numara korunur; dosyada `adlar_gecis` işareti). `ayarlar.json` dosyasına yazılmaz: her açılışta aynı karar yeniden verilir, kullanıcı katmanı bir kez taşınır.
  `ESLEME_SURUM` 4: Puantaj önbelleği yeniden hesaplanır.
- **Logo** (`Logo`): kaynak sırası `ayarlar.json` → `logolar {şirket: yol}`, `project.godot` `config/icon`, klasörde (derinlik ≤ 3; `.godot`, `node_modules`, `build`, `.git`, `_yedek*`, `addons` hariç) adı `logo*`/`icon*`/`favicon*`/`simge*` olan png/svg/webp/jpg.
  Kat verisine `klasor` eklendi (logo ve maket teması tahmini bu klasörü kullanır).
- **Tema** (`MaketTema`): `ayarlar.json` → `temalar {şirket: tema}`; yoksa şirket adı + klasör adı sözcük başı: oyun/game -> atari, web/site -> monitor, mobil/app -> telefon, yoksa tahta.

## v9.4 — `local_id` ve `son_mesaj` (Claude'a cevap)
- `son_mesaj` (müdür, string): son asistan turunun tam metni (`son_tur_metin`), `Yazi.duz_satirli` ile (satır sonları korunur; madde satırları "• " ile başlar, ardışık boş satırlar teke iner)  markdown/bağlantıdan arındırılmış, en çok 1500 karakter (sözcük sınırında kesilir, sonuna "…"). Son turda metin yoksa (ör. görev bildirimi ara turu) boş; arayüz `recap` ya da `last_text`'e düşer.
- `local_id` (müdür, string): Claude masaüstü uygulamasındaki oturum kimliği `local_<uuid>`; bulunamazsa `""`. Tek adaptör kuralı gereği okuma yalnız `okuyucu.gd`'de.
  - Kaynak (SALT OKU): `<claude_data_kok>/*/claude-code-sessions/*/*/local_*.json`; `claude_data_kok` = örnek alanı, yoksa ortam değişkeni `OFIS_CLAUDE_DATA`, yoksa `%LOCALAPPDATA%/Claude-Data`.
  - Alanlar: `sessionId` (zorunlu, `local_` ile başlamalı), `cliSessionId` (dosya başında) ve varsa `lastAssistantCliSessionId` (dosyanın SONUNA doğru; son 64 KB okunur). İkisi de aynı `local_id`'ye eşlenir; transcript dosya adı (= müdür `id`) bunlardan biridir. `isArchived` dikkate alınmaz (arşivliler de eşlenir).
  - Önbellek: dosya yolu + mtime; dizin en sık 60 sn'de bir taranır (`local_tara(zorla)` testte zorlar); silinen dosya haritadan düşer. Dizin yoksa sessizce boş.
- Kullanım: `uygulama.gd claude_gonder(mid, metin)` -> `claude://code/continue?session=<local_id>` (metin parametresi yok; kimlik `^local_[A-Za-z0-9_-]+$` doğrulanır).

## v10a — `baglam` ve `bekleme_bas` (Hangisine önce bakayım?)
- `bekleme_bas` (müdür, float unix sn): durum `waiting` ise bekleme başlangıcı (= `last_active`, son gerçek mesaj), değilse 0. Boşver (`_veriyi_isle` waiting→idle) yaşı da düşürür.
  Gösterim yardımcıları `scripts/bekleme.gd` (`Bekleme.yas_sn/yas_metni/bekliyor_metni/renk/kat_ozet/katlar_ozet`). Saat `Bekleme.simdi()`; örnek modda (`OFIS_ORNEK=1`) `veri_ver` fikstürün `now`'ına sabitler.
- `baglam` (müdür, sözlük): `{}` (usage yok: özellik sessizce kapalı) ya da `{token, pencere, oran, seviye}`.
  - token = SON asistan isteğinin `message.usage` girdi tokenları: `input_tokens + cache_creation_input_tokens + cache_read_input_tokens` (çıktı hariç). Aynı `requestId` birden çok satıra bölünür ve usage tekrarlanır: yalnız yeni requestId/değer güncellenir; 0 (sentetik) atlanır.
  - pencere/eşikler: `ayarlar.json` → `"baglam": {"pencere": 1000000, "uyari": 300000, "devir": 400000}` (kullanıcının 300–400 bin devir kuralı). seviye: normal | uyari (≥uyari) | devir (≥devir). oran = token/pencere (0–1).
  - Yalnız kuyruk (son 1 MB) okunur; kuyrukta usage yoksa `{}`.

## v10.1 — müdür `model` + Stüdyo Direktörü
- `model` (müdür, string): kuyruktaki SON asistan mesajının `message.model`'i, `Okuyucu.model_kisa` ile `opus | sonnet | haiku | fable | ""` (`<synthetic>` sayılmaz, önceki gerçek model kalır). İşçide aynı alan zaten `meta.json model`'den gelir (`claude-sonnet-5-5` ya da `sonnet` biçimleri).
- `direktor` (müdür, bool; `Isimler.isle` ekler): `model == "fable"`. Bu müdürün `rol`'ü "Stüdyo Direktörü" / "Studio Director". Görünüm tarifi `INCELEME_v10/FABLE_DIREKTOR.md`.
- Okuyucu düzeltmesi: `attachment.queued_command.prompt` dizi (içerik blokları) gelebilir; `str()` ile okunur (önceden o oturum hata verip atlanıyordu).

## v10.2 — üretim zinciri (kim kimin altında çalışıyor)
- Kaynak (SALT OKU): v9.4'teki `local_*.json` dosyaları. Dosya ≤ 4 MB ise TAMAMI okunur (`spawnedFrom` dosyanın ortasında olabilir; gerçek veri: 63 dosya, en büyük 318 KB, ort. 300 KB). Tam `JSON.parse` YOK (63 dosyada ~505 ms); ham metinde `"spawnedFrom":{` bulunur, yalnız o nesne dilimi ayrıştırılır (~55 ms; mtime önbelleği). > 4 MB: eski baş 8 KB + son 64 KB yolu, zincir alanları boş.
  Okunan: `spawnedFrom.sessionId` (üst `local_`), `spawnedFrom.name` (kısa ad), `spawnedFrom.title` (üstün başlığı, yedek), üst düzey `title` (`titleSource`'tan hemen önceki), `model` (`model_kisa`), `cwd`. İç haritalar: `_local_bilgi` local_id → {ust, ad_kisa, ust_baslik, baslik, model, cwd}; `_local_cli` local_id → [cli] (ters harita).
- `startChain` (`firstSessionId`, `depth`) KULLANILMAZ: yalnız otomatik başlatma zincirini sayar, gerçek tepe değildir (elle başlatılan devir halkasında sıfırlanır).
- Müdür alanları (`tara()` sonunda `zincir_uygula`, katlar kurulduktan sonra tek geçiş; `katlari_kur` tek başına üretmez):
  - `ust` (string): üst `local_id` ya da "". Üst 48 saat penceresinde/katta olmasa da dolu.
  - `ust_mid`: üst oturum bu çıktıda bir müdürse onun transcript `id`'si (aynı local'e birden çok transcript düşerse en yenisi), değilse "".
  - `ust_baslik`: üstün local `title`'ı, yoksa üst müdürün `title`'ı, yoksa `spawnedFrom.title`; markdown'suz, ≤ 60 karakter.
  - `kok`, `derinlik`, `ata`: aynı projede kalarak `ust` zincirinde çıkılabilen en üst `local_id`; `derinlik` = ona adım sayısı (kok = 0); `ata` = kok'tan doğrudan üste local_id dizisi. Aynı proje: iki halka da çıktıda ise kat adı eşit; değilse `cwd`'nin proje yolu (`_proje_yolu`; eşit ya da alt klasör) ya da o yolun kat adı (`_kat_adi`). Zincir başka projeye geçince, dosyası olmayan üstte ya da döngüde durur; en çok 64 adım. `local_id` yoksa kok "".
  - `rutbe`: "direktor" (müdür `model` == fable; boşsa local json modeli) | "serit" (doğrudan üstü direktör — proje sınırı aranmaz — ya da elle şerit etiketi var) | "".
  - `serit`, `serit_kaynak`: (a) kullanıcı katmanı `serit_etiketleri {local_id: "Etiket"}` → "kullanici"; (b) local başlıkta ya da müdür başlığında "<X> şeridi" / "<X> lane" → X, "baslik"; (c) yalnız rutbe "serit" ise başlıktan tahmin (sürüm `vNN` ve proje öneki FF/Fluff Frenzy/Overtime/kat adı atılır, ":" öncesi ilk 2 sözcük, ≤ 14 karakter; 2 sözcük sığmazsa ilki) → "tahmin"; (d) "" / "".
  - `cocuk_say` (int): bu oturumdan başlatılmış local oturum sayısı (pencere dışı dahil, bütün local dosyalardan).
  - `torun_etkin` (bool): bu çıktıdaki bir torunu (ust zinciri, proje sınırı yok) working/delegating/waiting.
- Elle etiket yazımı: `Okuyucu.serit_kaydet(local_id, etiket)` → `AyarKaynak.kullanici_yaz("serit_etiketleri", …)` (kullanıcı katmanı; `ayarlar.json`'a yazmaz). Boş etiket kaydı siler.
- Görünüm yardımcıları `scripts/zincir.gd` (`Zincir`, saf, saat parametreyle): `cocuklar(kat, local_id)`, `arsivde_mi(m, simdi)`, `ozet(kat, simdi)` = {direktorler, seritler, calisan_isci, arsiv, gorunen}, `yol(kat, m)`.
  Arşiv kuralı: state idle/away VE rutbe != direktor VE `torun_etkin` değil VE [sessizlik > 1 gün YA DA (rutbe "" VE `cocuk_say` > 0 VE sessizlik > 2 saat)].
- `ESLEME_SURUM` artırılmadı: kat/şirket eşlemesi değişmedi (Puantaj imzası etkilenmez).
- Gerçek veri ölçümü (2026-11-27, `tools/zincir_tablo.gd`): 51 müdür, 46'sı bağlı (spawnedFrom dolu), `ust` doğru 46/46 (%100). FF katı: 24 müdür (24 bağlı, 24 doğru); `Zincir.ozet`: direktör 1, şerit 2, görünen 7, arşiv 17 (torun yayılımı direktörde durur). İlk `tara()` 1555 → ~1630 ms (+%5).

## v10.3 — token defteri (ne harcadım / kim harcadı) + işçi `tur_say` + brifing
- Kaynak: Puantaj'ın mevcut artımlı satır döngüsü (`_ana_satir` / `_isci_satir` asistan dalı → `_token_isle`); satır başına JSON.parse YOK (dize araması, `rfind`).
- Tanım: asistan satırındaki `message.usage`: in = `input_tokens`, cc = `cache_creation_input_tokens`, cr = `cache_read_input_tokens`, out = `output_tokens`.
  **token = in + cc + out**; cr ayrı alan ("önbellek"). Para/fiyat hiçbir yerde yok. Model kısa adı `Okuyucu.model_kisa` (fable | opus | sonnet | haiku; bilinmeyen → "diger").
- Atlananlar: dört alan da 0; model `<synthetic>`.
- Tekilleştirme kararı (gerçek veri ölçümü, 2026-11-27, 355 jsonl / 3,2 GB, 22.735 istek):
  1. Aynı istek (`requestId`, yoksa `message.id`) birden çok satıra bölünür; usage satırlarda **birebir aynı** (fark 0) ve satırlar **her zaman art arda** (araya giren 0). → dosya başına yalnız son anahtar tutulur (`tok_rid`), küme yok.
  2. Dosyalar arası kopya: 530 anahtar >1 dosyada (dosya-içi toplam 147,4 M vs global 139,6 M, +%5,6). Hepsi fork/devirde kopyalanan satırlar: ana oturum kopyalarında satırın `sessionId`'si dosya adından farklı; işçi kopyalarında (subagents klasörü yeni oturum altına kopyalanmış) satırın `sessionId`'si üst klasör (müdür) adından farklı.
     → **Kural: satırın `sessionId`'si dosyanın kendi oturumu (`own`: ana = dosya adı, işçi = üst oturum klasörü) değilse sayılmaz.** Global küme yok (RAM +0). Sonuç global tekilleştirmeyle **birebir** aynı (139.943.249 = 139.943.249; cr, istek, bugün, yönetici/işçi de eşit; bağımsız `tools/token_say.js`).
     Bilinen sınır: kaynak oturum dosyası silinmiş bir fork'un kopya satırları hiç sayılmaz (ölçümde 0).
- Kayıt (dosyalar.json, `Puantaj.SURUM` 1 → 2; eski önbellek bütünüyle yeniden okunur): `tok {gün: {model: [in, cc, cr, out, istek]}}`, `tok_rid`, `own`. Gün = yerel saatle satır `timestamp` (`tarih_of`).
- Gün dosyası (`user://puantaj/YYYY-MM-DD.json`, kaynak silinse de kalır): `token: {oturum: {müdür_id: {sirket, y: {model: [5]}, i: {model: [5]}, teslim}}}`.
  y = müdürün kendi istekleri (ana dosya, müdür_id = dosya adı = okuyucu `id`); i = o müdürün işçileri (işçi dosyası, müdür = `r.ana`). teslim = o gün biten (meta `finished`) işçi sayısı.
- API (Puantaj, kilitli, kopya döner): `token_gun(tarih)`, `token_aralik(bas, bit)`, `token_bugun()`, `token_hafta()` →
  `{bas, bit, toplam:{token, cr, istek, in, cc, out}, model:{ad:{token, cr, istek}}, yonetici:{token, cr, istek}, isci:{token, cr, istek},
  oturum:{müdür_id:{token, cr, isci_token, yonetici_token, model, sirket, teslim}}, sirket:{ad:{token, cr}}}`. oturum.token = müdür + işçileri; oturum.model = müdürün en çok token harcadığı model.
  `token_oturum(mid, tarih)` → tek oturum sözlüğü (yoksa sıfırlı).
- CSV: mevcut sütunların sonuna `Token;Önbellek token` (EN `Tokens;Cache tokens`), tam sayı.
- İşçi `tur_say` (okuyucu, int ≥ 1): 1 (ilk istem) + işçi transcriptinde `"origin":{"kind":"coordinator"}` taşıyan user satırı (SendMessage / çalışırken gelen mesaj) ya da `attachment.queued_command` sayısı.
  Sayılmaz: tool_result, task-notification, peer (alt işçinin hand-back raporu), isMeta sistem satırları. Gerçek veri: 292 işçi dosyası, coordinator user 35 + queued coordinator 19, ikisi aynı mesajı tekrarlamıyor (çakışma 0).
  Artımlı: okuyucu önbelleğindeki özette `tur_ofset` / `tur_ek`; yalnız yeni baytlar okunur.
- Görünüm yardımcıları (`Zincir`, saf): `serit_anahtari(kat, m)` (direktör → "direktor"; kendi `serit`'i ya da ata zincirindeki en yakın şeridi; yoksa "diger"),
  `token_serit(kat, token_oturum)` → `{serit: {token, pay}}`, `brifing(kat, token_oturum, gun_bas, gun_bit)` → `{serit: {teslim, tur, token, bekleyen:[müdür adı]}}`
  (token_oturum = `token_gun(...)["oturum"]`; teslim gün boyu kesin; tur = gün içinde son hareketi olan pencere işçilerinin Σ(tur_say − 1), alt sınır; bekleyen = state waiting müdürlerin `ad`'ı).
- Örnek veri: `tests/fixtures/ornek_token.json` + `Puantaj.ornek_token_gun(i, dil)` (ekran görüntüsü betiklerinin sentetik günleri); `ornek_model*.json` işçilerinde `tur_say` (w3 2, w5 3, w7 2; EN w11 2).
- `ESLEME_SURUM` artırılmadı (kat eşlemesi değişmedi).
- Ölçüm: Puantaj ilk tarama (boş önbellek, `tools/token_tablo.gd --tekrar 3`) 7381/7415/7709 → 7776/7780/7814 ms (+%4,9); okuyucu ilk `tara()` 2482/2496/2643 → 2505/2437/2456 ms (değişmedi).

## v10.4 — hook köprüsü (isteğe bağlı)
- Amaç: "kim izin bekliyor" transcriptten görünmez; Claude Code hook'u olayı ≤ 3 sn'de bırakır. Varsayılan KAPALI; tepsi "Hook köprüsü: izin istemi kartı" (yalnız Windows), önce dosya yolu + eklenecek JSON gösterilir, "Ekle" onayıyla yazılır.
- Dosyalar: `~/.claude/settings.json` (ya da `OFIS_HOOK_SETTINGS`), biriktirme `%LOCALAPPDATA%/Overtime/hook/*.json` (`OFIS_HOOK_KLASOR`), yedek `user://hook_kopru/{yedek.json (ham bayt), meta.json {vardi, yazilan_sha256}}`.
- Eklenen girdiler: `hooks.PermissionRequest` (matcher `""`) ve `hooks.Notification` (matcher `permission_prompt`), `shell:"powershell"`, `async:true`, `timeout:10`. Komut tek satır, kişisel yol içermez: `%LOCALAPPDATA%\Overtime\hook` klasörü VARSA stdin'i `<guid>.json` olarak yazar; stdout/decision üretmez. Komut sonu `# overtime-hook v1` = işaret; işaret geçen her hook girdisi Overtime'ındır.
- Olay (`HookKopru.oku`, dosyayı okur ve siler): `{sid: session_id, olay: hook_event_name, arac: tool_name, ozet, ts, cwd}`. ozet = `tool_input.description || command || file_path || url` (Notification: `message`), tek satır, ≤ 80. Aynı sid için 30 sn içinde PermissionRequest + permission_prompt tek olay. > 10 dk eski dosya gösterilmeden silinir; ayrıştırılamayan dosya (≥ 3 sn yaşlı) silinir, `bozuk`++.
- Kart: tür `"izin"` (`bildir.izin`, tepsi Bildirimler'den kapatılabilir), `mid = sid`; müdür `id == sid` ile bulunur, yoksa kat "" ve ad = cwd son klasörü. Köprü açıkken 1 sn'de bir yalnız dizin listelenir; kapalıyken maliyet 0 (durum önbelleği açılışta ayar dosyasından okunur).
- Geri alma: ayar dosyası `yazilan_sha256` ile aynıysa yedek bayt bayt geri konur (dosya yoktuysa silinir); kullanıcı arada düzenlediyse yalnız işaretli girdiler çıkar, boşalan matcher/olay/`hooks` kaldırılır. Yazılırken tam sayı değerli float'lar int'e çevrilir (`30`, `30.0` değil), anahtar sırası korunur, JSON ayrıştırılamıyorsa ya da kök nesne değilse hata (dosyaya dokunulmaz).
- Test güvenliği: `OFIS_TEST=1` iken `OFIS_HOOK_SETTINGS` yoksa her yazma hata döner; `OFIS_HOOK_ACIK=1` (yalnız testte) köprüyü ayar dosyasına dokunmadan açık sayar.

## v10.4 — okuyucu sağlığı (D2)
- `tara()` üst düzey `"saglik"`: `{satir, bozuk, bilinmeyen, bilinmeyen_turler (en sık 5), cc_surum, kanarya, uyari, sebep}`. Kaynak: ana transcript kuyruk satırları (`_oturum_ozeti` penceresi; işçi dosyaları sayılmaz); dosya başı sayaçlar özet önbelleğinde, her `tara()` penceredeki dosyaların toplamı.
- Satır başına JSON.parse YOK (`Okuyucu.saglik_say`, dize araması). Tür: `{"type":"X"` ile başlayan satırda X; `parentUuid`'li satırda `"type":"X","uuid|message|subtype"`. `BILINEN_TUR` dışı = bilinmeyen.
- bozuk: `{` ile başlamayan, `}` ile bitmeyen ya da tür bulunmayan satır. Son satır yazılmakta olabilir: bozuksa sayılmaz.
- kanarya (true = sağlam): `satir < 50` ya da en az bir assistant (`message` + `usage` + `timestamp`) ve bir user satırı görüldü. cc_surum: en büyük `"version"` (bilgi; karar vermez).
- uyari = kanarya false VEYA (satir ≥ 200 ve bozuk/satir > %2) VEYA (satir ≥ 200 ve bilinmeyen/satir > %25); sebep önceliği kanarya > bozuk > bilinmeyen. Eşikler `okuyucu.gd` başında sabit.
- Gerçek veri (2026-11-27): satir 16 544, bozuk 0, bilinmeyen 0, cc_surum 2.1.330, uyari false.
- Sağlamlık: okuyucuda JSON `JSON.new().parse` ile sessiz (`_json`), dize alanları null-güvenli (`_s`; `"stop_reason": null` artık SCRIPT ERROR değil).
- NUL: araç çıktısındaki `\u0000` kaçışları (UTF-16 metin) Godot JSON'unda her biri "Unexpected NUL character" basıyordu; `_json` ayrıştırmadan önce `�` yapar (sonuç aynı: Godot da U+FFFD koyuyordu).
- Hata 8: işçi `tur_say` artık yalnız gösterilen ≤6 işçide sayılır (değer aynı, tam ve artımlı); yalnız tool_result taşıyan satırlar kimlikleri için ayrıştırılmaz. `tara()` çıktısı A/B'de bayt bayt aynı (saglik hariç).

## v10.4 — ad durumu ayrı dosyada (ilk açılışta ayar yazımı yok)
- `Isimler` kalıcı durumu (`mudur_sira`, `mudur_sira_son`, `mudur_kat`, `havuz_atama`) `user://ofis_durum.json`'a yazılır (`Isimler.durum_yolu_of`: "ofis_ayarlar" → "ofis_durum"; testte `ofis_durum_test.json`; başka yolda aynı dosya). Okuma: ayar dosyasındaki eski anahtarlar + durum dosyası (durum ezer); ayar dosyasına artık yazılmaz. Elle isim (`isimler`) kullanıcı ayarıdır, ayar dosyasında kalır.
- Dil: ayar dosyası yoksa İngilizce ve hiçbir şey yazılmaz. Dosya var ama `dil` yoksa: `surum` ya da `mudur_sira` varsa eski kullanıcı → Türkçe (bir kez yazılır), yoksa İngilizce (yazılmaz).
- Doğrulama: `tools/ilk_acilis_testi.ps1 -Exe <dağıtım exe>` (boş sahte APPDATA, gizli masaüstü): ayar dosyası 0, exe klasörü farkı 0, `~/.claude/settings.json` değişmedi. `tests/test_ilk_acilis.gd` (headless).
