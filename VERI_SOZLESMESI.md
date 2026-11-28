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
          "son_tur_kaynak": "insan",   # insan | gorev (task-notification / alt ajan teslimi ara turu)
          "son_tur_wrapup": false,     # son turda wrap_up çağrıldı mı
          "son_tur_soru": "",          # son turun wrap_up ask'i
          "bekleyen_arac": false,      # sonucu gelmemiş tool_use var (uzun komut) → state working; 3 saatten eskiyse false
          "bekleyen_arac_ad": "", "bekleyen_arac_ts": 0.0,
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
5. cwd yol parçaları sondan başa `kat_adlari`'nda (`.../magic-sell/frontend` -> MagicSell; anahtar "/" içerirse yol sonu eşleşmesi: `oyun/oyun` -> Makine)  6. klasörün son adı.
Anahtar kelimeler kelime başında eşleşir. Düz "başka/baska", "ofis", "randevu", "v7", "patch", "tess" anahtar DEĞİL (Türkçe sözcük / yanlış eşleşme). Kat adları:
Başka (baska-site/account/sunum), Uğrak (uğrak, baska-randevu), Serbest Masa (atlas, gezirota; geçici ad), Ortak Ofis (eski Merkez; geçici ad; game-tester, Starlace),
Chalk & Felt (bilardo/snooker; eski geçici ad Oyun Salonu), Overtime Studio, Fluff Frenzy, MagicSell, Makine.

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
