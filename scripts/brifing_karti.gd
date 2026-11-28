class_name BrifingKarti
extends Control
## v10.3 E5 — Günün brifingi kâğıt kartı (Ekip ağacı kalıbı): bir katın şerit başına günü. 420×660, kaydırmasız.
## Şerit başına: teslim (biten işçi), ek tur, token, bekleyen müdür adları. Veri: Zincir.brifing + Puantaj.token_gun (veri turunda hesaplanır).
## goster(kat_key) · guncelle() · kaydir(dir) · hedef_at(p) ; saf: tarih_metni(tarih)

const W := 420
const H := 660
const KART := Rect2(18, 96, 384, 548)
const KENAR := 14.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")
const MAX_SERIT := 6

var app: Node = null
var kat_key := ""
var kay := Kaydirici.new()       ## kaydırmasız kart (uygulama.kaydirici() için)
var hover := ""
var tarih := ""                  ## gün anahtarı "YYYY-MM-DD"
var b: Dictionary = {}           ## Zincir.brifing sonucu {serit: {teslim, tur, token, bekleyen}}
var sira: Array = []             ## görünen şerit anahtarları (direktör, token azalan, diğer)
var toplam := {"teslim": 0, "tur": 0, "token": 0}
var kat_ad := ""
var _ic: Control
var _hazir := false              ## Puantaj hazır mıydı (token verisi var mı)

func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	_ic = Control.new()
	_ic.position = KART.position + Vector2(0, 6.0)
	_ic.size = KART.size - Vector2(0, 12)
	_ic.clip_contents = true
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ic.draw.connect(_ic_ciz)
	add_child(_ic)

func goster(k: String) -> void:
	kat_key = k
	guncelle()

func guncelle() -> void:
	b = {}
	sira = []
	toplam = {"teslim": 0, "tur": 0, "token": 0}
	kat_ad = ""
	var veri: Dictionary = app.get("_veri") if app != null else {}
	var kat: Dictionary = {}
	for f in veri.get("floors", []):
		if String(f.get("key", "")) == kat_key:
			kat = f
	if not kat.is_empty():
		kat_ad = String(kat.get("name", ""))
		var p = app.get("puantaj") if app != null else null
		_hazir = p != null and p.hazir_mi
		var bas := 0.0
		var oturum := {}
		if _hazir:
			tarih = p.bugun_anahtar()
			bas = p.gun_epoch(tarih)
			oturum = p.token_gun(tarih)["oturum"]
		else:
			var sn := Bekleme.simdi()
			tarih = Time.get_date_string_from_unix_time(int(sn + Puantaj.sistem_tz()))
			bas = float(Time.get_unix_time_from_datetime_string(tarih + "T00:00:00")) - Puantaj.sistem_tz()
		b = Zincir.brifing(kat, oturum, bas, bas + 86400.0)
		var ks: Array = b.keys()
		ks.sort_custom(func(x, y):
			var rx := 0 if String(x) == Zincir.SERIT_DIREKTOR else (2 if String(x) == Zincir.SERIT_DIGER else 1)
			var ry := 0 if String(y) == Zincir.SERIT_DIREKTOR else (2 if String(y) == Zincir.SERIT_DIGER else 1)
			if rx != ry:
				return rx < ry
			if int(b[x]["token"]) != int(b[y]["token"]):
				return int(b[x]["token"]) > int(b[y]["token"])
			return String(x) < String(y))
		sira = ks
		for k in b:
			toplam["teslim"] += int(b[k]["teslim"])
			toplam["tur"] += int(b[k]["tur"])
			toplam["token"] += int(b[k]["token"])
	queue_redraw()
	if _ic:
		_ic.queue_redraw()

func kaydir(_dir: int) -> void:
	pass

func hedef_at(p: Vector2) -> Dictionary:
	if KART.has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

## "2026-11-25" -> TR "25.11.2026", EN "2026-11-25".
static func tarih_metni(t: String) -> String:
	var p := t.split("-")
	if Dil.en_mi() or p.size() != 3:
		return t
	return "%s.%s.%s" % [p[2], p[1], p[0]]

## Teslim / ek tur / token özet satırı (test de bunu kullanır).
static func ozet_metni(teslim: int, tur: int, token: int) -> String:
	return Dil.t("Teslim %d · ek tur %d · %s token") % [teslim, tur, Bekleme.token_metni(token)]

# ---------------------------------------------------------------- çizim
func _draw() -> void:
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	var sekme := Rect2(KART.position.x + 14, KART.position.y - 24 + 4, 150, 24)
	Yazi.kutu(self, sekme, Color("e8c46a"), 8.0, YAZI, 2.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	Yazi.kutu(self, Rect2(sekme.position + Vector2(2, 14), Vector2(sekme.size.x - 4, 12)), Color("e8c46a"), 0.0)
	Yazi.yaz(self, Dil.t("BRİFİNG"), sekme.position + Vector2(10, 3), 12, YAZI, Color("e8c46a"))

func _ic_ciz() -> void:
	var c := _ic
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 8.0
	if kat_ad == "" and b.is_empty():
		return
	Yazi.yaz(c, Dil.t("Günün brifingi · %s") % tarih_metni(tarih), Vector2(x, y), 17, YAZI, KAGIT, bw)
	y += Yazi.yuk(17) + 1.0
	Yazi.yaz(c, kat_ad, Vector2(x, y), 12, SOLUK, KAGIT, bw)
	y += Yazi.yuk(12) + 3.0
	c.draw_rect(Rect2(x, y, bw, 1.5), Color("c9bfa6"))
	y += 8.0
	if sira.is_empty():
		Yazi.yaz(c, Dil.t("Bu katta görünür oturum yok."), Vector2(x, y), 12, SOLUK, KAGIT, bw)
		return
	var tt := Dil.t("Toplam: %s") % ozet_metni(int(toplam["teslim"]), int(toplam["tur"]), int(toplam["token"]))
	for l in Yazi.sar(tt, 12, bw, 2):
		Yazi.yaz(c, String(l), Vector2(x, y), 12, YAZI, KAGIT)
		y += Yazi.yuk(12)
	y += 8.0
	var son := KART.size.y - 12.0 - 8.0
	var cizilen := 0
	for k in sira:
		if cizilen >= MAX_SERIT:
			break
		var h := _blok_yuk(k, bw)
		if y + h > son - (Yazi.yuk(12) + 6.0 if cizilen < sira.size() - 1 else 0.0):
			break
		_blok(c, String(k), x, y, bw, h)
		y += h + 6.0
		cizilen += 1
	if cizilen < sira.size():
		Yazi.yaz(c, Dil.t("+%d daha") % (sira.size() - cizilen), Vector2(x + 2.0, y), 12, SOLUK, KAGIT, bw)

func _bekleyen_satirlari(k: String, bw: float) -> Array:
	var bk: Array = b[k]["bekleyen"]
	if bk.is_empty():
		return []
	return Yazi.sar(Dil.t("Bekleyen: %s") % ", ".join(PackedStringArray(bk)), 12, bw - 36.0, 2)

func _blok_yuk(k: String, bw: float) -> float:
	var n := _bekleyen_satirlari(k, bw).size()
	return 8.0 + Yazi.yuk(13) + 3.0 + Yazi.yuk(12) + (4.0 + n * Yazi.yuk(12) if n > 0 else 0.0) + 8.0

func _blok(c: CanvasItem, k: String, x: float, y: float, bw: float, h: float) -> void:
	var o: Dictionary = b[k]
	Yazi.kutu(c, Rect2(x, y, bw, h), KAGIT2, 8.0, Color("c9bfa6"), 1.5)
	var ad := PuantajPano.serit_adi(k)
	var dir := k == Zincir.SERIT_DIREKTOR
	var tx := x + 10.0
	if dir:
		Yazi.ikon(c, "yildiz", Vector2(tx + 6.0, y + 8.0 + Yazi.yuk(13) * 0.5), 5.5, Color("8a5a00"), KAGIT2)
		tx += 16.0
	Yazi.yaz(c, ad, Vector2(tx, y + 8.0), 13, YAZI, KAGIT2, bw - (tx - x) - 12.0)
	var cy := y + 8.0 + Yazi.yuk(13) + 3.0
	Yazi.yaz(c, ozet_metni(int(o["teslim"]), int(o["tur"]), int(o["token"])), Vector2(x + 10.0, cy), 12, SOLUK, KAGIT2, bw - 20.0)
	cy += Yazi.yuk(12) + 4.0
	var bl := _bekleyen_satirlari(k, bw)
	if not bl.is_empty():
		Yazi.ikon(c, "kum", Vector2(x + 16.0, cy + Yazi.yuk(12) * 0.5), 4.6, Color("8a5a00"), KAGIT2)
		for l in bl:
			Yazi.yaz(c, String(l), Vector2(x + 28.0, cy), 12, YAZI, KAGIT2, bw - 36.0)
			cy += Yazi.yuk(12)
