class_name KariyerKarti
extends Control
## v8 B2 — Çalışan kariyer kartı (TASARIM_V4 §1): kâğıt kart + Kaydirici. Detayda bir işçi satırına tık, sağ tık → "Kariyer", müdür başlığında "Kariyer" bağlantısı,
## ya da Puantaj panosunda çalışan satırı. Geri: ← / Esc. Veri: Puantaj.kariyer(ad) (süreler aktif süredir, "≈" ile yazılır).
## goster(ad, tur) · guncelle() · kaydir(dir) · hedef_at(p)

const W := 420
const H := 660
const KART := Rect2(18, 96, 384, 548)
const KENAR := 14.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")

var app: Node = null
var ad := ""
var tur := ""
var kay := Kaydirici.new()
var hover := ""
var _ic: Control
var _k: Dictionary = {}
var _yonetici_ek: Dictionary = {}     ## müdür için: {verilen_is, adim}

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
	kay.degisti = func(): _ic.queue_redraw()

func goster(a: String, t: String) -> void:
	ad = a
	tur = t
	kay.ofs = 0.0
	guncelle()

func guncelle() -> void:
	_k = {}
	_yonetici_ek = {}
	var p: Puantaj = app.puantaj if app != null else null
	if p != null and p.hazir_mi and ad != "":
		_k = p.kariyer(ad)
		if String(_k.get("tur", tur)) != "":
			tur = String(_k.get("tur", tur))
		if tur == "mudur":
			var gl := p.gunler_listesi()
			if not gl.is_empty():
				var a := p.aralik(String(gl[0]), p.bugun_anahtar())
				var cc: Dictionary = a["calisan"].get(String(_k.get("kayit_ad", ad)), {})
				_yonetici_ek = {"verilen_is": int(cc.get("verilen_is", 0)), "adim": int(cc.get("adim", 0))}
	queue_redraw()
	if _ic:
		_ic.queue_redraw()

func kaydir(dir: int) -> void:
	kay.tekerlek(dir)
	_ic.queue_redraw()

func hedef_at(p: Vector2) -> Dictionary:
	if KART.has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

func _draw() -> void:
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	var sekme := Rect2(KART.position.x + 14, KART.position.y - 24 + 4, 150, 24)
	Yazi.kutu(self, sekme, Color("e8c46a"), 8.0, YAZI, 2.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	Yazi.kutu(self, Rect2(sekme.position + Vector2(2, 14), Vector2(sekme.size.x - 4, 12)), Color("e8c46a"), 0.0)
	Yazi.yaz(self, Dil.t("KARİYER KARTI"), sekme.position + Vector2(10, 3), 12, YAZI, Color("e8c46a"))

func _ic_ciz() -> void:
	var c := _ic
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 8.0 - kay.ofs
	var tip := PuantajPano.ad_tipi(ad, tur)
	# --- başlık: portre + ad + rol + en sevdiği araç unvanı
	PuantajPano.portre(c, Rect2(x, y, 78, 86), tip, tur)
	var tx := x + 92.0
	Yazi.yaz(c, ad, Vector2(tx, y + 2), 22, YAZI, KAGIT, bw - 92.0)
	Yazi.yaz(c, PuantajPano.unvan_of(ad, tur), Vector2(tx, y + 2 + Yazi.yuk(22)), 13, SOLUK, KAGIT, bw - 92.0)
	var unvan := String(_k.get("unvan", ""))
	if unvan != "":
		var pl := Yazi.plaka(c, unvan, Vector2(tx, y + 2 + Yazi.yuk(22) + Yazi.yuk(13) + 6), 13, Yazi.MUREKKEP, Color("ffd23f"), Vector2(9, 2), 9.0, bw - 92.0 - 22.0)
		Yazi.ikon(c, "yildiz", Vector2(pl.end.x + 14, pl.get_center().y), 6.0, Color("c77d00"))
	y += 86.0 + 12.0
	if not bool(_k.get("bulundu", false)):
		var p: Puantaj = app.puantaj if app != null else null
		var neden := Dil.t("Puantaj şu an kapalı.") if p == null else (Dil.t("Puantaj hâlâ hesaplanıyor…") if not p.hazir_mi else Dil.t("Bu çalışan için henüz kayıt yok."))
		Yazi.yaz(c, neden, Vector2(x, y), 14, SOLUK, KAGIT, bw)
		_kay_duzenle(y + 30.0 + kay.ofs)
		return
	if bool(_k.get("birlesik", false)):   # v9.4.2: numaralı müdür masası -> şirket müdürünün toplu kaydı
		Yazi.yaz(c, Dil.t("%s'nun tüm müdür masaları birlikte") % String(_k.get("kayit_ad", ad)), Vector2(x, y), 12, SOLUK, KAGIT, bw)
		y += Yazi.yuk(12) + 8.0
	# --- sayılar
	var g: Dictionary = _k["gorev"]
	var tw := (bw - 12.0) / 3.0
	var s1 := [[str(int(g["toplam"])), Dil.t("toplam görev")], [str(int(g["hafta"])), Dil.t("bu hafta")], [str(int(g["bugun"])), Dil.t("bugün")]]
	for i in 3:
		PuantajPano.stat(c, Rect2(x + i * (tw + 6.0), y, tw, 46), String(s1[i][0]), String(s1[i][1]))
	y += 46.0 + 6.0
	var s2 := [[PuantajPano.sure(float(_k["sn_toplam"])), Dil.t("toplam çalışma")], [PuantajPano.sure(float(_k["ort_gorev_sn"])), Dil.t("ortalama görev")], [str(int(_k["arac_cagrisi"])), Dil.t("araç çağrısı")]]
	for i in 3:
		PuantajPano.stat(c, Rect2(x + i * (tw + 6.0), y, tw, 46), String(s2[i][0]), String(s2[i][1]))
	y += 46.0 + 12.0
	if tur == "mudur" and not _yonetici_ek.is_empty():
		y = PuantajPano.baslik(c, Dil.t("MÜDÜR"), x, y, bw)
		Yazi.yaz(c, Dil.t("%d işçiye iş verdi · %d plan adımı bitirdi") % [int(_yonetici_ek["verilen_is"]), int(_yonetici_ek["adim"])], Vector2(x, y), 13, YAZI, KAGIT, bw)
		y += Yazi.yuk(13) + 12.0
	# --- şirketler
	y = PuantajPano.baslik(c, Dil.t("EN ÇOK ÇALIŞTIĞI ŞİRKETLER"), x, y, bw)
	var sl: Array = _k.get("sirketler", [])
	if sl.is_empty():
		Yazi.yaz(c, Dil.t("Henüz şirket kaydı yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	var en := 1.0
	for s in sl:
		en = maxf(en, float(s["sn"]))
	for s in sl:
		var rk := Yazi.sirket_renk(String(s["sirket"]))
		var sag := PuantajPano.sure(float(s["sn"]))
		var sw := Yazi.olc(sag, 12)
		Yazi.yaz(c, String(s["sirket"]), Vector2(x, y), 13, YAZI, KAGIT, bw - sw - 10.0)
		Yazi.yaz(c, sag, Vector2(x + bw - sw, y + 1), 12, SOLUK, KAGIT)
		y += Yazi.yuk(13) + 2.0
		Yazi.kutu(c, Rect2(x, y, bw, 8), Color("d9cfb4"), 4.0)
		Yazi.kutu(c, Rect2(x, y, maxf(8.0, bw * float(s["sn"]) / en), 8), rk, 4.0)
		y += 8.0 + 8.0
	y += 4.0
	# --- son 5 görev
	y = PuantajPano.baslik(c, Dil.t("SON 5 GÖREV"), x, y, bw)
	var sg: Array = _k.get("son_gorevler", [])
	if sg.is_empty():
		Yazi.yaz(c, Dil.t("Henüz biten görev yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	for gv in sg:
		var h := 12.0 + Yazi.yuk(13) + Yazi.yuk(11) + 4.0
		Yazi.kutu(c, Rect2(x, y, bw, h), KAGIT2, 8.0, Color("c9bfa6"), 1.0)
		var rk2 := Yazi.sirket_renk(String(gv["sirket"]))
		c.draw_rect(Rect2(x + 1, y + 8, 4, h - 16), rk2)
		var sag2 := PuantajPano.sure(float(gv["sn"]))
		var sw2 := Yazi.olc(sag2, 12)
		Yazi.yaz(c, Yazi.duz(String(gv["baslik"])), Vector2(x + 12, y + 5), 13, YAZI, KAGIT2, bw - 24.0 - sw2 - 8.0)
		Yazi.yaz(c, sag2, Vector2(x + bw - sw2 - 8, y + 6), 12, YAZI, KAGIT2)
		Yazi.yaz(c, String(gv["sirket"]), Vector2(x + 12, y + 5 + Yazi.yuk(13)), 11, SOLUK, KAGIT2, bw - 24.0)
		y += h + 5.0
	y += 8.0
	# --- en sevdiği araç
	y = PuantajPano.baslik(c, Dil.t("EN SEVDİĞİ ARAÇ"), x, y, bw)
	var arac := String(_k.get("sevdigi_arac", ""))
	if arac != "":
		Yazi.yaz(c, "%s · %s" % [Yazi.kisalt(arac, 13, 170.0), unvan], Vector2(x, y), 14, YAZI, KAGIT, bw)
		y += Yazi.yuk(14) + 6.0
		Yazi.yaz(c, Dil.t("Süreler aktif çalışma süresidir (≈)."), Vector2(x, y), 11, SOLUK, KAGIT, bw)
		y += Yazi.yuk(11)
	else:
		Yazi.yaz(c, Dil.t("Henüz araç kaydı yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	_kay_duzenle(y + 14.0 + kay.ofs)

func _kay_duzenle(toplam: float) -> void:
	var gorunur := _ic.size.y
	var org := _ic.position
	kay.adim = 40.0
	kay.duzen(Rect2(org, _ic.size), Rect2(org.x + _ic.size.x - Kaydirici.BAR_W - 2.0, org.y + 2.0, Kaydirici.BAR_W, gorunur - 4.0), toplam, gorunur)
	kay.ciz(_ic, org, Color(0.16, 0.14, 0.2, 0.12), Color(0.16, 0.14, 0.2, 0.5), Color(0.16, 0.14, 0.2, 0.8))
