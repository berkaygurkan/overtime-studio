class_name OfisDuzenle
extends Control
## v9.6 U2 — "Ofisini düzenle" paneli (kâğıt kart, PuantajPano deseni + Kaydirici). Bir katın adı, rengi, logosu ve maket temasını düzenler.
## Ayar yazımı: AyarKaynak.kullanici_yaz("renkler"|"logolar"|"temalar", kat_adi, deger) (null = otomatik). Her değişiklikten sonra panel yeniden çizilir,
## app.ofis_yenile() (varsa) çağrılır; sahne_ofis ayrıca AyarKaynak.surum değişimini kendiliğinden izler.
## Arayüz: var app · goster(kat: Dictionary) · yenile() · hedef_at(p) -> Dictionary · kaydir(dir) · fare_tikla(p) -> bool · tus(ev) -> bool · var kay (Kaydirici) · var hover
##   hedef_at tipleri: "duzen" (kimlik: ad|renk:i|renk_oto|logo_oto|logo_rozet|logo_dosya|tema:<ad>|tema_oto) ve "pasif". Geri'yi app yönetir (←, Esc, sağ tık).
## Test: test_dosya (app.test iken "Dosya seç…" diyalog açmaz, bu yolu kullanır).

const W := 420
const H := 660
const KART := Rect2(12, 58, 396, 548)
const GERI_R := Rect2(10, 10, 74, 30)       ## ofis görünümündeki "‹ Geri" ile aynı yer ve stil
const BITTI_R := Rect2(12, 614, 396, 36)
const KENAR := 14.0
const IC_Y := 66.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")
const SECILI := Color("e8c46a")
const HOVER := Color("e4d9bd")
const CIZGI := Color("c9bfa6")
const TEMA_AD := {
	"bilardo": "Bilardo", "pelus": "Peluş", "tezgah": "Tezgah", "takvim": "Takvim", "plaza": "Plaza",   # dil: yok (kullanımda Dil.t)
	"disli": "Dişli", "atari": "Atari", "monitor": "Monitör", "telefon": "Telefon", "tahta": "Tahta",   # dil: yok (kullanımda Dil.t)
}
const TEMA_RENK := {
	"bilardo": Color("2f8f5b"), "pelus": Color("f2a7c3"), "tezgah": Color("c98a4b"), "takvim": Color("e8e1cf"), "plaza": Color("5d6f8c"),
	"disli": Color("8a8f98"), "atari": Color("8656d2"), "monitor": Color("3a8ae0"), "telefon": Color("1fa7b8"), "tahta": Color("f6f0e1"),
}

var app: Node = null
var kat: Dictionary = {}
var kay := Kaydirici.new()
var hover := ""
var test_dosya := ""                 ## test: "Dosya seç…" bu yolu uygular (diyalog açılmaz) # dil: yok (yorum)
var _ic: Control
var _hedefler: Array = []

func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	_ic = Control.new()
	_ic.position = Vector2(KART.position.x, IC_Y)
	_ic.size = Vector2(KART.size.x, KART.end.y - IC_Y - 8.0)
	_ic.clip_contents = true
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ic.draw.connect(_ic_ciz)
	add_child(_ic)
	kay.degisti = func(): _ic.queue_redraw()

# ---------------------------------------------------------------- arayüz
func goster(k: Dictionary) -> void:
	kat = k
	kay.ofs = 0.0
	hover = ""
	yenile()

func yenile() -> void:
	queue_redraw()
	if _ic:
		_ic.queue_redraw()

func kaydir(dir: int) -> void:
	kay.tekerlek(dir)
	if _ic:
		_ic.queue_redraw()

func _ad() -> String:
	return String(kat.get("name", ""))

func _klasor() -> String:
	return String(kat["klasor"]) if kat.has("klasor") else String(kat.get("path", ""))

func hedef_at(p: Vector2) -> Dictionary:
	if GERI_R.has_point(p):
		return {"tip": "duzen", "kimlik": "geri", "r": GERI_R, "nokta": GERI_R.position}
	if BITTI_R.has_point(p):
		return {"tip": "duzen", "kimlik": "bitti", "r": BITTI_R, "nokta": BITTI_R.position}
	if _ic != null and Rect2(_ic.position, _ic.size).has_point(p):
		for h in _hedefler:
			if (h["r"] as Rect2).has_point(p):
				return h
	if KART.has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

## Tıklama: bir seçenek üzerindeyse uygular ve true döner.
func fare_tikla(p: Vector2) -> bool:
	var h := hedef_at(p)
	if String(h.get("tip", "")) != "duzen":
		return false
	_uygula(String(h["kimlik"]))
	return true

func tus(ev: InputEvent) -> bool:
	if ev is InputEventKey and ev.pressed:
		var r := kay.tus(ev.keycode)
		if r:
			_ic.queue_redraw()
		return r
	return false

# ---------------------------------------------------------------- değişiklik
func _uygula(kim: String) -> void:
	if kim == "geri" or kim == "bitti":   # ←/Esc/sağ tık Geri ile aynı kapatma yolu
		if app != null and app.has_method("geri"):
			app.geri()
		return
	var ad := _ad()
	if ad == "":
		return
	if kim == "ad":
		if app != null and app.has_method("kat_ad_sor"):
			app.kat_ad_sor(String(kat.get("key", ad)))
		return
	elif kim.begins_with("renk:"):
		AyarKaynak.kullanici_yaz("renkler", ad, int(kim.substr(5)))
	elif kim == "renk_oto":
		AyarKaynak.kullanici_yaz("renkler", ad, null)
	elif kim == "logo_oto":
		AyarKaynak.kullanici_yaz("logolar", ad, null)
	elif kim == "logo_rozet":
		AyarKaynak.kullanici_yaz("logolar", ad, "rozet")
	elif kim == "logo_dosya":
		_dosya_sec()
		return
	elif kim.begins_with("tema:"):
		AyarKaynak.kullanici_yaz("temalar", ad, kim.substr(5))
	elif kim == "tema_oto":
		AyarKaynak.kullanici_yaz("temalar", ad, null)
	else:
		return
	_degisti()

func _degisti() -> void:
	yenile()
	if app != null and app.has_method("ofis_yenile"):
		app.ofis_yenile()

func _dosya_sec() -> void:
	var test: bool = app != null and ("test" in app) and bool(app.test)
	if test:
		if test_dosya != "":
			_logo_dosya_ayarla(test_dosya)
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		return
	DisplayServer.file_dialog_show(Dil.t("Logo seç"), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp,*.svg;" + Dil.t("Görseller")]), _dosya_secildi)

func _dosya_secildi(durum: bool, yollar: PackedStringArray, _filtre: int) -> void:
	if durum and yollar.size() > 0:
		_logo_dosya_ayarla(yollar[0])

func _logo_dosya_ayarla(yol: String) -> void:
	AyarKaynak.kullanici_yaz("logolar", _ad(), yol)
	_degisti()

# ---------------------------------------------------------------- durum okuma
func _renk_idx() -> int:
	var d = AyarKaynak.kullanici().get("renkler", {})
	if d is Dictionary and d.has(_ad()):
		return clampi(int(d[_ad()]), 0, Yazi.SIRKET_PALET.size() - 1)
	return -1

func _logo_mod() -> String:
	var d = AyarKaynak.kullanici().get("logolar", {})
	if d is Dictionary and d.has(_ad()):
		return "rozet" if String(d[_ad()]) == "rozet" else "dosya"
	return "oto"

func _logo_yol() -> String:
	var d = AyarKaynak.kullanici().get("logolar", {})
	return String(d.get(_ad(), "")) if d is Dictionary else ""

func _tema_secili() -> String:
	var d = AyarKaynak.kullanici().get("temalar", {})
	if d is Dictionary and d.has(_ad()):
		return String(d[_ad()])
	return ""

# ---------------------------------------------------------------- çizim
func _draw() -> void:
	Yazi.plaka(self, Dil.t("Ofisini düzenle · %s") % _ad(), Vector2(96, 10), 15, Color("ffd24a"), Yazi.KOYU, Vector2(10, 3), 8.0, 310.0, Color(1, 1, 1, 0.5))
	Yazi.plaka(self, Dil.t("Değişiklikler anında ofise uygulanır"), Vector2(96, 34), 12, Color("c9d2ea"), Yazi.KOYU, Vector2(8, 1), 6.0, 300.0)
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	var gh: bool = hover == "geri" or (app != null and "_dugme_hover" in app and String(app._dugme_hover) == "geri")
	Yazi.kutu(self, GERI_R, Yazi.KOYU, 8.0, Color("9fb4ff") if gh else Color(1, 1, 1, 0.25), 1.5)
	Yazi.ikon(self, "geri", GERI_R.position + Vector2(15, 15), 6.0, Color("cfe0ff"))
	Yazi.yaz(self, Dil.t("Geri"), GERI_R.position + Vector2(26, 5), 14, Color.WHITE, Yazi.KOYU)
	var bh := hover == "bitti"
	var bbg := Color("ffe27a") if bh else Color("ffd23f")
	Yazi.kutu(self, BITTI_R, bbg, 8.0, YAZI, 1.5)
	Yazi.yaz_orta(self, Dil.t("Bitti"), BITTI_R.get_center(), 14, Yazi.MUREKKEP, bbg)

func _hedef_ekle(r: Rect2, kim: String) -> void:
	var rr := Rect2(r.position + _ic.position, r.size)
	_hedefler.append({"tip": "duzen", "kimlik": kim, "r": rr, "nokta": rr.position})

func _baslik(c: CanvasItem, t: String, x: float, y: float, bw: float) -> float:
	Yazi.yaz(c, t, Vector2(x, y), 12, SOLUK, KAGIT)
	c.draw_rect(Rect2(x, y + Yazi.yuk(12) + 1.0, bw, 1.5), CIZGI)
	return y + Yazi.yuk(12) + 8.0

## Düğme: seçiliyse sarı + kalın kenar + ✓; metin ortada ya da solda. Dönen: alt y.
func _dugme(c: CanvasItem, r: Rect2, metin: String, kim: String, secili: bool, nokta := Color(0, 0, 0, 0), alt := "") -> void:
	var hv := hover == kim
	var bg := SECILI if secili else (HOVER if hv else KAGIT2)
	Yazi.kutu(c, r, bg, 8.0, YAZI if secili else Color("b6a98a"), 2.5 if secili else 1.5)
	var tx := r.position.x + 10.0
	if nokta.a > 0.0:
		Yazi.kutu(c, Rect2(tx, r.position.y + r.size.y * 0.5 - 7.0, 14, 14), nokta, 4.0, YAZI, 1.5)
		tx += 22.0
	var rezerv := 28.0 if secili else 12.0
	if alt == "":
		Yazi.yaz(c, metin, Vector2(tx, r.position.y + (r.size.y - Yazi.yuk(13)) * 0.5), 13, YAZI, bg, r.end.x - tx - rezerv)
	else:
		var h2 := Yazi.yuk(13) + Yazi.yuk(11)
		Yazi.yaz(c, metin, Vector2(tx, r.position.y + (r.size.y - h2) * 0.5), 13, YAZI, bg, r.end.x - tx - rezerv)
		Yazi.yaz(c, alt, Vector2(tx, r.position.y + (r.size.y - h2) * 0.5 + Yazi.yuk(13)), 11, SOLUK, bg, r.end.x - tx - rezerv)
	if secili:
		Yazi.ikon(c, "tik", Vector2(r.end.x - 15.0, r.position.y + r.size.y * 0.5), 6.0, YAZI)
	_hedef_ekle(r, kim)

func _ic_ciz() -> void:
	var c := _ic
	_hedefler.clear()
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 6.0 - kay.ofs
	var ad := _ad()
	if ad == "":
		Yazi.yaz(c, Dil.t("Düzenlenecek kat seçilmedi."), Vector2(x, y), 14, YAZI, KAGIT)
		return
	# --- Ad
	y = _baslik(c, Dil.t("AD"), x, y, bw)
	var bwid := 112.0
	Yazi.yaz(c, ad, Vector2(x, y + (36.0 - Yazi.yuk(16)) * 0.5), 16, YAZI, KAGIT, bw - bwid - 12.0)
	_dugme(c, Rect2(x + bw - bwid, y, bwid, 36), Dil.t("Değiştir…"), "ad", false)
	y += 36.0 + 14.0
	# --- Renk
	y = _baslik(c, Dil.t("RENK"), x, y, bw)
	var secili := _renk_idx()
	var oto_renk := Yazi.sirket_renk(ad)
	var n: int = Yazi.SIRKET_PALET.size()
	var kare := 36.0
	var bosluk := (bw - kare * n) / float(n - 1)
	for i in n:
		var r := Rect2(x + i * (kare + bosluk), y, kare, kare)
		var rk: Color = Yazi.SIRKET_PALET[i]
		var s := i == secili
		Yazi.kutu(c, r, rk, 8.0, YAZI if s else Color(0, 0, 0, 0.25), 3.0 if s else 1.0)
		if s:
			Yazi.ikon(c, "tik", r.get_center(), 8.0, Color.WHITE if Yazi.oran(rk, Color.WHITE) >= Yazi.oran(rk, Color.BLACK) else Color.BLACK)
		_hedef_ekle(r, "renk:%d" % i)
	y += kare + 8.0
	_dugme(c, Rect2(x, y, bw, 32), Dil.t("Otomatik"), "renk_oto", secili < 0, oto_renk if secili < 0 else Color(0, 0, 0, 0))
	y += 32.0 + 14.0
	# --- Logo
	y = _baslik(c, Dil.t("LOGO"), x, y, bw)
	var lg: Dictionary = Logo.sirket_logo(ad, _klasor(), Yazi.sirket_renk(ad))
	var pr := Rect2(x, y, 96, 96)
	Yazi.kutu(c, pr.grow(4.0), Color("2a3358"), 8.0, YAZI, 2.0)
	c.draw_texture_rect(lg["tex"], pr, false)
	var cap := Dil.t("8-bit rozet") if String(lg["tur"]) == "rozet" else Dil.t("8-bit proje logosu")
	Yazi.yaz(c, cap, Vector2(x, y + 96.0 + 8.0), 11, SOLUK, KAGIT, 110.0)
	var ox := x + 112.0
	var ow := bw - 112.0
	var mod := _logo_mod()
	_dugme(c, Rect2(ox, y, ow, 34), Dil.t("Otomatik (proje logosu)"), "logo_oto", mod == "oto")
	_dugme(c, Rect2(ox, y + 40, ow, 34), Dil.t("Baş harf rozeti"), "logo_rozet", mod == "rozet")
	var yol := _logo_yol()
	_dugme(c, Rect2(ox, y + 80, ow, 40), Dil.t("Dosya seç…"), "logo_dosya", mod == "dosya", Color(0, 0, 0, 0), yol.get_file() if mod == "dosya" else "png · jpg · webp · svg")
	y += 96.0 + 8.0 + Yazi.yuk(11) + 14.0
	# --- Maket teması
	y = _baslik(c, Dil.t("MAKET TEMASI"), x, y, bw)
	var tsec := _tema_secili()
	var cur_tema := MaketTema.sec(ad, _klasor())
	_dugme(c, Rect2(x, y, bw, 38), Dil.t("Otomatik"), "tema_oto", tsec == "", Color(0, 0, 0, 0), Dil.t("şu an: %s") % Dil.t(String(TEMA_AD.get(cur_tema, cur_tema))))
	y += 38.0 + 6.0
	var cw := (bw - 6.0) / 2.0
	for i in MaketTema.TEMALAR.size():
		var t: String = MaketTema.TEMALAR[i]
		var r := Rect2(x + (i % 2) * (cw + 6.0), y + (i / 2) * 38.0, cw, 32)
		_dugme(c, r, Dil.t(String(TEMA_AD.get(t, t))), "tema:" + t, tsec == t, TEMA_RENK.get(t, Color("999999")))
	y += ((MaketTema.TEMALAR.size() + 1) / 2) * 38.0 + 8.0
	# --- kaydırma
	var toplam := y + kay.ofs
	var gorunur := _ic.size.y
	var org := _ic.position
	kay.adim = 40.0
	kay.duzen(Rect2(org, _ic.size), Rect2(org.x + _ic.size.x - Kaydirici.BAR_W - 2.0, org.y + 2.0, Kaydirici.BAR_W, gorunur - 4.0), toplam, gorunur)
	kay.ciz(c, org, Color(0.16, 0.14, 0.2, 0.12), Color(0.16, 0.14, 0.2, 0.5), Color(0.16, 0.14, 0.2, 0.8))
