class_name EkipAgaci
extends Control
## v10.2b — Ekip ağacı kâğıt kartı (TASARIM_V10_2_ZINCIR.md §6): bir katın üretim zinciri. 420×660, kaydırmasız.
## Seviye 0 direktör(ler) → 1 şerit yöneticileri ve diğer görünür müdürler → 2 işçiler (çalışan + son 3 saatte biten) ve alt müdürler.
## En çok MAX_DUGUM düğüm satırı + "+N daha"; altta "arşiv · N" (tıkla → aynı kartta düz arşiv listesi, geri ok ile döner).
## goster(kat_key) · guncelle() · kaydir(dir) · hedef_at(p) · arsiv_acik_mi() · arsiv_kapat() ; statik: agac_kur(veri, kat_key, simdi)

const W := 420
const H := 660
const KART := Rect2(18, 96, 384, 548)
const KENAR := 14.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const GRI := Color("5f5f5f")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")
const SATIR_H := 22.0
const GIRINTI := 18.0
const MAX_DUGUM := 15
const MAX_SEVIYE := 2
const ARSIV_MAX := 20
const ISCI_BITTI_SN := 10800.0   ## işçi "son 3 saatte bitti" ise ağaçta kalır

var app: Node = null
var kat_key := ""
var kay := Kaydirici.new()       ## kaydırmasız kart: içerik her zaman sığar (uygulama.kaydirici() için)
var hover := ""
var _ic: Control
var _arsiv_modu := false
var _agac: Dictionary = {}
var satir_rect := {}             ## test: {kimlik: Rect2 (_ic yerel)} (düğümler: "dugum:<mid>:<i>")
var arsiv_r := Rect2()           ## test: "arşiv · N" satırı (_ic yerel)   # dil: yok
var geri_ok_r := Rect2()         ## test: arşiv listesinin geri oku (_ic yerel)
var _hedefler: Array = []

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
	_arsiv_modu = false
	guncelle()

func guncelle() -> void:
	var veri: Dictionary = app.get("_veri") if app != null else {}
	_agac = agac_kur(veri, kat_key, Bekleme.simdi())
	queue_redraw()
	if _ic:
		_ic.queue_redraw()

func kaydir(_dir: int) -> void:
	pass

func arsiv_acik_mi() -> bool:
	return _arsiv_modu

func arsiv_kapat() -> void:
	_arsiv_modu = false
	guncelle()

func arsiv_ac() -> void:
	_arsiv_modu = true
	guncelle()

func hedef_at(p: Vector2) -> Dictionary:
	if _ic != null and Rect2(_ic.position, _ic.size).has_point(p):
		for h in _hedefler:
			if (h["r"] as Rect2).has_point(p):
				return h
	if KART.has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

func _hedef_ekle(r: Rect2, h: Dictionary) -> void:
	h["r"] = Rect2(r.position + _ic.position, r.size)
	h["nokta"] = (h["r"] as Rect2).position
	_hedefler.append(h)

# ---------------------------------------------------------------- veri (saf)
static func _etkin(st: String) -> bool:
	return st in ["working", "delegating", "waiting"]

static func _sirala(a: Array) -> void:
	a.sort_custom(func(x, y):
		var ex := _etkin(String((x as Dictionary).get("state", "")))
		var ey := _etkin(String((y as Dictionary).get("state", "")))
		if ex != ey:
			return ex
		return float((x as Dictionary).get("last_active", 0.0)) > float((y as Dictionary).get("last_active", 0.0)))

## Kat ağacı. Dönen: {kat_ad, satirlar: [{tur: "mudur"|"isci", seviye, ust (satır idx ya da -1), mid, m|w, durum, ad, yas_sn, kat}], daha, arsiv: [müdür], toplam}
## kat_key bu katın müdürlerinden + (başka katlarda olsa da) onların görünür alt zincirinden kurulur. Direktör varsa direktörsüz kökler seviye 1'e iner.
static func agac_kur(veri: Dictionary, kat_key: String, simdi: float) -> Dictionary:
	var out := {"kat_ad": "", "satirlar": [], "daha": 0, "arsiv": [], "toplam": 0}
	var katlar: Array = veri.get("floors", [])
	var kat: Dictionary = {}
	for f in katlar:
		if String(f.get("key", "")) == kat_key:
			kat = f
	if kat.is_empty():
		return out
	out["kat_ad"] = String(kat.get("name", ""))
	var oz := Zincir.ozet(kat, simdi)
	out["arsiv"] = oz["arsiv"]
	# düğüm kümesi: katın görünür müdürleri + alt zincirleri (tüm katlar, yalnız görünür olanlar)
	var kume: Array = []
	var var_ := {}   # mid -> true
	for m in oz["gorunen"]:
		kume.append(m)
		var_[String(m.get("id", ""))] = true
	var i := 0
	while i < kume.size():
		var lid := String((kume[i] as Dictionary).get("local_id", ""))
		i += 1
		if lid == "":
			continue
		for f in katlar:
			for c in Zincir.cocuklar(f, lid):
				var cid := String(c.get("id", ""))
				if not var_.has(cid) and not Zincir.arsivde_mi(c, simdi):
					var_[cid] = true
					kume.append(c)
	var by_lid := {}
	for m in kume:
		var l := String((m as Dictionary).get("local_id", ""))
		if l != "" and not by_lid.has(l):
			by_lid[l] = m
	var kat_ad_of := {}   # mid -> kat adı (yalnız başka katlardakiler)
	for f in katlar:
		if String(f.get("key", "")) != kat_key:
			for m in f.get("managers", []):
				kat_ad_of[String(m.get("id", ""))] = String(f.get("name", ""))
	var cocuk := {}   # üst mid -> [müdür]
	var kokler: Array = []
	for m in kume:
		var u := String((m as Dictionary).get("ust", ""))
		if u != "" and by_lid.has(u) and by_lid[u] != m:
			var um: Dictionary = by_lid[u]
			var uid := String(um.get("id", ""))
			if not cocuk.has(uid):
				cocuk[uid] = []
			(cocuk[uid] as Array).append(m)
		else:
			kokler.append(m)
	var direktorler: Array = []
	var digerleri: Array = []
	for m in kokler:
		if String((m as Dictionary).get("rutbe", "")) == "direktor":
			direktorler.append(m)
		else:
			digerleri.append(m)
	_sirala(direktorler)
	_sirala(digerleri)
	var sat: Array = []
	var toplam := [0]
	var kok_sev := 1 if not direktorler.is_empty() else 0
	var ekle_mudur := func(self_f: Callable, m: Dictionary, sev: int, ust_i: int) -> void:
		toplam[0] += 1
		var idx := -1
		if sev <= MAX_SEVIYE and sat.size() < MAX_DUGUM:
			idx = sat.size()
			sat.append({"tur": "mudur", "seviye": sev, "ust": ust_i, "mid": String(m.get("id", "")), "m": m, "durum": String(m.get("state", "idle")),
				"ad": String(m.get("ad", "")), "yas_sn": maxf(simdi - float(m.get("last_active", simdi)), 0.0), "kat": String(kat_ad_of.get(String(m.get("id", "")), ""))})
		# işçiler
		var ws: Array = []
		for w in m.get("workers", []):
			var ws_st := String(w.get("state", ""))
			if ws_st == "working" or (simdi - float(w.get("last_active", 0.0))) <= ISCI_BITTI_SN:
				ws.append(w)
		for w in ws:
			toplam[0] += 1
			if idx >= 0 and sev + 1 <= MAX_SEVIYE and sat.size() < MAX_DUGUM:
				var wad := String(w.get("ad", ""))
				if wad == "":
					wad = Sprites.unvan(String(w.get("type", "")))
				sat.append({"tur": "isci", "seviye": sev + 1, "ust": idx, "mid": String(m.get("id", "")), "w": w, "durum": String(w.get("state", "done")),
					"ad": wad, "yas_sn": maxf(simdi - float(w.get("last_active", simdi)), 0.0), "kat": ""})
		var cs: Array = (cocuk.get(String(m.get("id", "")), []) as Array).duplicate()
		_sirala(cs)
		for c in cs:
			self_f.call(self_f, c, sev + 1, idx if idx >= 0 else ust_i)
	for m in direktorler:
		ekle_mudur.call(ekle_mudur, m, 0, -1)
	for m in digerleri:
		ekle_mudur.call(ekle_mudur, m, kok_sev, -1)
	out["satirlar"] = sat
	out["toplam"] = toplam[0]
	out["daha"] = maxi(toplam[0] - sat.size(), 0)
	return out

# ---------------------------------------------------------------- çizim
func _draw() -> void:
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	var sekme := Rect2(KART.position.x + 14, KART.position.y - 24 + 4, 150, 24)
	Yazi.kutu(self, sekme, Color("e8c46a"), 8.0, YAZI, 2.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	Yazi.kutu(self, Rect2(sekme.position + Vector2(2, 14), Vector2(sekme.size.x - 4, 12)), Color("e8c46a"), 0.0)
	Yazi.yaz(self, Dil.t("EKİP DOSYASI"), sekme.position + Vector2(10, 3), 12, YAZI, Color("e8c46a"))

func _satir_yas(sn: float) -> String:
	return Bekleme.yas_metni(sn)

func _ic_ciz() -> void:
	var c := _ic
	_hedefler.clear()
	satir_rect.clear()
	arsiv_r = Rect2()
	geri_ok_r = Rect2()
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 8.0
	if _agac.is_empty():
		return
	if _arsiv_modu:
		_arsiv_ciz(c, x, y, bw)
		return
	Yazi.yaz(c, Dil.t("EKİP AĞACI"), Vector2(x, y), 17, YAZI, KAGIT, bw)
	y += Yazi.yuk(17) + 1.0
	Yazi.yaz(c, String(_agac.get("kat_ad", "")), Vector2(x, y), 12, SOLUK, KAGIT, bw)
	y += Yazi.yuk(12) + 3.0
	c.draw_rect(Rect2(x, y, bw, 1.5), Color("c9bfa6"))
	y += 8.0
	var sat: Array = _agac["satirlar"]
	if sat.is_empty():
		Yazi.yaz(c, Dil.t("Bu katta görünür oturum yok."), Vector2(x, y), 12, SOLUK, KAGIT, bw)
		y += 26.0
	var satir_y: Array = []
	for i in sat.size():
		var s: Dictionary = sat[i]
		var sev := int(s["seviye"])
		var rx := x + sev * GIRINTI
		var cy := y + SATIR_H * 0.5
		satir_y.append(cy)
		# bağ çizgileri: üstün gövde çizgisinden bu satıra (1 px)
		var ust_i := int(s["ust"])
		if ust_i >= 0 and ust_i < satir_y.size() and sev > 0:
			var bx := x + (sev - 1) * GIRINTI + 7.0
			c.draw_rect(Rect2(bx, float(satir_y[ust_i]) + 7.0, 1.0, cy - float(satir_y[ust_i]) - 7.0), Color("a89c82"))
			c.draw_rect(Rect2(bx, cy, rx - bx - 2.0, 1.0), Color("a89c82"))
		var kimlik := "dugum:%s:%d" % [String(s["mid"]), i]
		var r := Rect2(rx, y, x + bw - rx, SATIR_H)
		var hv := hover == kimlik
		var bg := Color("e4d9bd") if hv else KAGIT
		if hv:
			Yazi.kutu(c, r, bg, 6.0)
		var cp := Yazi.cip(c, String(s["durum"]), Vector2(rx + 2.0, y + 1.0), 11, false)
		var ys := _satir_yas(float(s["yas_sn"]))
		var yw := Yazi.olc(ys, 11)
		var arsiv := String(s["tur"]) == "mudur" and Zincir.arsivde_mi(s["m"], Bekleme.simdi())
		var fg := GRI if arsiv else YAZI
		var ad := String(s["ad"])
		if String(s.get("kat", "")) != "":
			ad = "%s · %s" % [String(s["kat"]), ad]
		var tx := rx + 2.0 + cp.size.x + 6.0
		var mudur := String(s["tur"]) == "mudur"
		var dir := mudur and (bool((s["m"] as Dictionary).get("direktor", false)) or String((s["m"] as Dictionary).get("rutbe", "")) == "direktor")
		if dir:
			Yazi.ikon(c, "yildiz", Vector2(tx + 6.0, y + SATIR_H * 0.5), 5.5, Color("8a5a00"), bg)
			tx += 16.0
		Yazi.yaz(c, ad, Vector2(tx, y + 3.0), 12 if mudur else 11, fg, bg, maxf(x + bw - yw - 12.0 - tx, 40.0))
		Yazi.yaz(c, ys, Vector2(x + bw - yw - 4.0, y + 4.0), 11, SOLUK, bg)
		satir_rect[kimlik] = r
		_hedef_ekle(r, {"tip": "ekip_dugum", "mid": String(s["mid"]), "kimlik": kimlik})
		y += SATIR_H
	var daha := int(_agac.get("daha", 0))
	if daha > 0:
		y += 4.0
		Yazi.yaz(c, Dil.t("+%d daha") % daha, Vector2(x + 2.0, y), 12, SOLUK, KAGIT, bw)
		y += Yazi.yuk(12) + 4.0
	# arşiv satırı (kartın altına sabit)
	var an: int = (_agac["arsiv"] as Array).size()
	var at := Dil.t("arşiv · %d") % an
	var aw := Yazi.olc(at, 12) + 22.0
	var ar := Rect2(x, KART.size.y - 12.0 - 8.0 - Yazi.yuk(12) - 8.0, aw, Yazi.yuk(12) + 8.0)
	var ahv := hover == "arsiv"
	var abg := Color("34406a") if ahv else Yazi.KOYU
	if an == 0:
		abg = Color("d9cfb4")
	Yazi.kutu(c, ar, abg, 8.0, Color("ffd24a") if an > 0 else Color("a89c82"), 1.5)
	Yazi.yaz(c, at, ar.position + Vector2(11, 4), 12, Color.WHITE if an > 0 else YAZI, abg)
	arsiv_r = ar
	if an > 0:
		_hedef_ekle(ar, {"tip": "ekip_arsiv", "kimlik": "arsiv"})

func _arsiv_ciz(c: CanvasItem, x: float, y: float, bw: float) -> void:
	var gr := Rect2(x, y - 2.0, 34.0, Yazi.yuk(17) + 6.0)
	var ghv := hover == "arsiv_geri"
	var gbg := Color("34406a") if ghv else Yazi.KOYU
	Yazi.kutu(c, gr, gbg, 8.0, Color("ffd24a"), 1.5)
	Yazi.ikon(c, "geri", gr.get_center() - Vector2(1, 0), 6.0, Color("cfe0ff"), gbg)
	geri_ok_r = gr
	_hedef_ekle(gr, {"tip": "ekip_arsiv_geri", "kimlik": "arsiv_geri"})
	var ar: Array = _agac["arsiv"]
	Yazi.yaz(c, Dil.t("ARŞİV · %d") % ar.size(), Vector2(x + 44.0, y), 17, YAZI, KAGIT, bw - 44.0)
	y += Yazi.yuk(17) + 2.0
	Yazi.yaz(c, String(_agac.get("kat_ad", "")), Vector2(x + 44.0, y), 12, SOLUK, KAGIT, bw - 44.0)
	y += Yazi.yuk(12) + 3.0
	c.draw_rect(Rect2(x, y, bw, 1.5), Color("c9bfa6"))
	y += 8.0
	var liste: Array = ar.duplicate()
	_sirala(liste)
	var simdi := Bekleme.simdi()
	for i in mini(liste.size(), ARSIV_MAX):
		var m: Dictionary = liste[i]
		var kimlik := "dugum:%s:%d" % [String(m.get("id", "")), i]
		var r := Rect2(x, y, bw, SATIR_H)
		var hv := hover == kimlik
		var bg := Color("e4d9bd") if hv else KAGIT
		if hv:
			Yazi.kutu(c, r, bg, 6.0)
		var cp := Yazi.cip(c, String(m.get("state", "away")), Vector2(x + 2.0, y + 1.0), 11, false)
		var ys := _satir_yas(maxf(simdi - float(m.get("last_active", simdi)), 0.0))
		var yw := Yazi.olc(ys, 11)
		var tx := x + 2.0 + cp.size.x + 6.0
		Yazi.yaz(c, String(m.get("ad", "")), Vector2(tx, y + 3.0), 12, GRI, bg, maxf(x + bw - yw - 12.0 - tx, 40.0))
		Yazi.yaz(c, ys, Vector2(x + bw - yw - 4.0, y + 4.0), 11, SOLUK, bg)
		satir_rect[kimlik] = r
		_hedef_ekle(r, {"tip": "ekip_dugum", "mid": String(m.get("id", "")), "kimlik": kimlik})
		y += SATIR_H
	if liste.size() > ARSIV_MAX:
		Yazi.yaz(c, Dil.t("+%d daha") % (liste.size() - ARSIV_MAX), Vector2(x + 2.0, y + 4.0), 12, SOLUK, KAGIT, bw)
