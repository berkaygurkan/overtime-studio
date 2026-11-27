class_name Bekleme
## v10a: "Hangisine önce bakayım?" ortak yardımcıları (bekleme yaşı, kat özeti, bağlam halkası). Saf/statik; çizim yok.
## Saat: simdi() (test: sahte_sn >= 0 ise o). Veri: müdür alanları `state`, `bekleme_bas` (unix sn), `arka_plan`, `baglam` (okuyucu.gd).

static var sahte_sn := -1.0   ## test: >= 0 ise unix saat budur

## Kehribar ailesi (kırmızı YOK): taze -> yaşlı koyulaşır.
const KEHRIBAR := Color("F5B83D")        # 0–5 dk (olay rengi ile aynı)
const KEHRIBAR_KOYU := Color("E09A1F")   # 5–30 dk
const KEHRIBAR_YASLI := Color("C77A12")  # >30 dk (nabız 2× hızlı)
const BAGLAM_NORMAL := Color("8FA3BF")
const BAGLAM_UYARI := Color("F5B83D")
const BAGLAM_DEVIR := Color("E07B1F")


static func simdi() -> float:
	return sahte_sn if sahte_sn >= 0.0 else Time.get_unix_time_from_system()


## Müdür bekliyorsa saniye cinsinden yaşı, değilse -1.
static func yas_sn(m: Dictionary) -> float:
	if String(m.get("state", "")) != "waiting":
		return -1.0
	var bas := float(m.get("bekleme_bas", 0.0))
	if bas <= 0.0:
		bas = float(m.get("last_active", 0.0))
	if bas <= 0.0:
		return 0.0
	return maxf(0.0, simdi() - bas)


## "şimdi" (<1 dk) · "14 dk" · "2 sa" · "2 sa 5 dk" (<10 sa) · "3 gün"
static func yas_metni(sn: float) -> String:
	if sn < 60.0:
		return Dil.t("şimdi")
	var dk := int(sn / 60.0)
	if dk < 60:
		return Dil.t("%d dk") % dk
	var sa := dk / 60
	if sa >= 24:
		return Dil.t("%d gün") % (sa / 24)
	var kalan := dk % 60
	if sa < 10 and kalan > 0:
		return Dil.t("%d sa %d dk") % [sa, kalan]
	return Dil.t("%d sa") % sa


## "Seni bekliyor · 14 dk"
static func bekliyor_metni(m: Dictionary) -> String:
	var y := yas_sn(m)
	return Dil.t("Seni bekliyor") if y < 0.0 else Dil.t("Seni bekliyor · %s") % yas_metni(y)


## v10.6: arka planda süren işin EN ESKİ başlangıcı (yalnız geçen süre, tahmin yok). Kaynaklar: müdürün arka plan komutu (arka_ts),
## transcript'e satır yazmayan uzun aracı (bekleyen_arac_ts) ve (isciler=true ise) çalışan işçilerin started'ı. Yoksa 0.
static func suruyor_ts(m: Dictionary, isciler := true) -> float:
	var adaylar: Array = []
	if bool(m.get("arka_plan", false)):
		adaylar.append(arka_ts(m))
	if bool(m.get("bekleyen_arac", false)):
		adaylar.append(float(m.get("bekleyen_arac_ts", 0.0)))
	if isciler:
		for w in m.get("workers", []):
			if w is Dictionary and String(w.get("state", "")) == "working":
				adaylar.append(float(w.get("started", 0.0)))
	var en := 0.0
	for t in adaylar:
		if float(t) > 0.0 and (en == 0.0 or float(t) < en):
			en = float(t)
	return en


## v10.6: müdürün arka plan komutunun başlangıcı (okuyucu "arka_ts"; v10.6 öncesi veride bekleyen_arac_ts'e düşer).
static func arka_ts(m: Dictionary) -> float:
	var t := float(m.get("arka_ts", 0.0))
	return t if t > 0.0 else float(m.get("bekleyen_arac_ts", 0.0))


## v10.6: "sürüyor · 14 dk" (yalnız geçen süre; 1 dk altı "sürüyor · 40 sn").
static func suruyor_metni(sn: float) -> String:
	return Dil.t("sürüyor · %s") % Detay.fmt_dur(sn)


static func renk(sn: float) -> Color:
	if sn >= 30.0 * 60.0:
		return KEHRIBAR_YASLI
	if sn >= 5.0 * 60.0:
		return KEHRIBAR_KOYU
	return KEHRIBAR


## Nabız periyodu (sn): yaşlı bekleyen 2× hızlı.
static func nabiz_sn(sn: float) -> float:
	return 1.0 if sn >= 30.0 * 60.0 else 2.0


## Kat özeti: {bekleyen: n, en_eski_sn: float (-1 yoksa), en_eski_ad: String, arka: n (arka plan komutu çalışan müdür)}
static func kat_ozet(kat: Dictionary) -> Dictionary:
	var o := {"bekleyen": 0, "en_eski_sn": -1.0, "en_eski_ad": "", "arka": 0}
	for m in kat.get("managers", []):
		var y := yas_sn(m)
		if y >= 0.0:
			o["bekleyen"] += 1
			if y > float(o["en_eski_sn"]):
				o["en_eski_sn"] = y
				o["en_eski_ad"] = String(m.get("ad", m.get("title", "")))
		if bool(m.get("arka_plan", false)):
			o["arka"] += 1
	return o


## Birden çok katın (gizli katlar çipi) özeti: aynı alanlar.
static func katlar_ozet(katlar: Array) -> Dictionary:
	var o := {"bekleyen": 0, "en_eski_sn": -1.0, "en_eski_ad": "", "arka": 0}
	for k in katlar:
		var z := kat_ozet(k)
		o["bekleyen"] += int(z["bekleyen"])
		o["arka"] += int(z["arka"])
		if float(z["en_eski_sn"]) > float(o["en_eski_sn"]):
			o["en_eski_sn"] = z["en_eski_sn"]
			o["en_eski_ad"] = z["en_eski_ad"]
	return o


## Bağlam: {} ya da {token, pencere, oran, seviye}. Kısa metin "≈312k" / "≈1,2M".
static func token_metni(t: int) -> String:
	if t >= 1000000 and t % 1000000 == 0:
		return "≈%dM" % (t / 1000000)
	if t >= 1000000:
		var mm := "≈%.1fM" % (t / 1000000.0)
		return mm if Dil.en_mi() else mm.replace(".", ",")
	return "≈%dk" % int(round(t / 1000.0))


static func baglam_renk(b: Dictionary) -> Color:
	match String(b.get("seviye", "normal")):
		"devir":
			return BAGLAM_DEVIR
		"uyari":
			return BAGLAM_UYARI
	return BAGLAM_NORMAL


## İpucu/detay cümlesi: "Bağlam ≈312k / 1M · doluyor" ; devir: "· yeni oturum öner"
static func baglam_metni(b: Dictionary) -> String:
	if b.is_empty():
		return ""
	var s := Dil.t("Bağlam %s / %s") % [token_metni(int(b["token"])), token_metni(int(b["pencere"])).trim_prefix("≈")]
	match String(b.get("seviye", "normal")):
		"devir":
			s += Dil.t(" · yeni oturum öner")
		"uyari":
			s += Dil.t(" · doluyor")
	return s


## Halka çizimi (2B katman, CanvasItem). r: yarıçap, kalınlık px. Arka halka soluk, dolu kısım seviye renginde. Saat yönünde, tepeden.
static func halka_ciz(ci: CanvasItem, merkez: Vector2, r: float, b: Dictionary, kalinlik := 2.0) -> void:
	if b.is_empty():
		return
	var c := baglam_renk(b)
	ci.draw_arc(merkez, r, 0.0, TAU, 24, Color(c, 0.25), kalinlik, true)
	var oran := clampf(float(b.get("oran", 0.0)), 0.0, 1.0)
	if oran > 0.0:
		ci.draw_arc(merkez, r, -PI / 2.0, -PI / 2.0 + TAU * oran, maxi(4, int(24 * oran)), c, kalinlik, true)
