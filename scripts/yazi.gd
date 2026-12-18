class_name Yazi
extends RefCounted
## Tam çözünürlüklü 2B yazı + durum dili + vektör ikonlar (TASARIM_V3).
## Kural: en küçük yazı 11 gerçek px, her yazı kendi plakası/zemini üstünde, kontrast >= 4.5 (kayit ile ölçülür).
## Font: Nunito (OFL) 800 ağırlık. Simgeler glif değil, vektör çizilir (fontta yok diye kaybolmasın).

const MIN_PX := 11
const KOYU := Color("171b2b")       ## koyu plaka
const MUREKKEP := Color("1d1828")   ## açık zemin üstü yazı
const BEYAZ := Color("ffffff")
const KAGIT := Color("f6f0e1")
const KAGIT_YAZI := Color("2a2433")

static var _font: Font
static var _sb: StyleBoxFlat
static var kayit: Array = []       ## ölçüm: {m, px, fg, bg}
static var kayit_acik := false

## Durum dili (her yerde aynı): renk + ikon + kelime.
const DURUM := {
	"working": {"ad": "Çalışıyor", "renk": Color("46c878"), "ikon": "play"}, # dil: yok (kaynak, durum() çevirir)
	"delegating": {"ad": "İşçileri izliyor", "renk": Color("3cc4d8"), "ikon": "dots"}, # dil: yok (kaynak, durum() çevirir)
	"waiting": {"ad": "Seni bekliyor", "renk": Color("ffd23f"), "ikon": "unlem"}, # dil: yok (kaynak, durum() çevirir)
	"idle": {"ad": "Bitti", "renk": Color("aab3c4"), "ikon": "tik"}, # dil: yok (kaynak, durum() çevirir)
	"done": {"ad": "Bitti", "renk": Color("aab3c4"), "ikon": "tik"}, # dil: yok (kaynak, durum() çevirir)
	"stale": {"ad": "Yanıt yok", "renk": Color("f5903a"), "ikon": "z"}, # dil: yok (kaynak, durum() çevirir)
	"away": {"ad": "Arşiv", "renk": Color("cdc8e0"), "ikon": "ay"}, # dil: yok (kaynak, durum() çevirir)
}

static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://fonts/Nunito.ttf")
		fv.variation_opentype = {2003265652: 800}
		_font = fv
	return _font

static func lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

static func oran(a: Color, b: Color) -> float:
	var la := lum(a)
	var lb := lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

## Zemin rengine göre okunur yazı rengi (siyaha yakın ya da beyaz).
static func yazi_rengi(bg: Color) -> Color:
	return MUREKKEP if oran(MUREKKEP, bg) >= oran(BEYAZ, bg) else BEYAZ

## "ad" cizim aninda cevrilir (DURUM daki Turkce kaynak anahtardir; kopya doner).
static func durum(d: String) -> Dictionary:
	var dd: Dictionary = (DURUM.get(d, DURUM["idle"]) as Dictionary).duplicate()
	dd["ad"] = Dil.t(String(dd["ad"]))
	return dd

static func olc(metin: String, px: int) -> float:
	return font().get_string_size(metin, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(px, MIN_PX)).x

static func yuk(px: int) -> float:
	return font().get_height(maxi(px, MIN_PX))

static func kisalt(metin: String, px: int, maxw: float) -> String:
	if maxw <= 0.0 or olc(metin, px) <= maxw:
		return metin
	var s := metin
	while s.length() > 1 and olc(s + "…", px) > maxw:
		s = s.substr(0, s.length() - 1)
	return s.strip_edges() + "…"

## Sözcük sarma: en fazla max_satir satır, son satır kısaltılır.
static func sar(metin: String, px: int, maxw: float, max_satir: int) -> Array:
	var tum: Array = []
	var cur := ""
	for w in metin.split(" ", false):
		var cand: String = w if cur == "" else cur + " " + w
		if cur == "" or olc(cand, px) <= maxw:
			cur = cand
		else:
			tum.append(cur)
			cur = w
	if cur != "":
		tum.append(cur)
	var out: Array = []
	for i in mini(tum.size(), max_satir):
		out.append(tum[i])
	if tum.size() > max_satir:
		out[max_satir - 1] = kisalt(" ".join(tum.slice(max_satir - 1)) + " …", px, maxw)
	for i in out.size():
		out[i] = kisalt(out[i], px, maxw)
	return out

static func _not(metin: String, px: int, fg: Color, bg: Color) -> void:
	if kayit_acik:
		kayit.append({"m": metin, "px": px, "fg": fg, "bg": bg})

## Düz yazı: sol-üst köşe (pos) verilir. bg yalnız ölçüm içindir (altındaki gerçek zemin).
static func yaz(c: CanvasItem, metin: String, pos: Vector2, px: int, fg: Color, bg: Color, maxw := 0.0) -> float:
	px = maxi(px, MIN_PX)
	var t := kisalt(metin, px, maxw)
	var f := font()
	c.draw_string(f, Vector2(roundf(pos.x), roundf(pos.y + f.get_ascent(px))), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, fg)
	_not(t, px, fg, bg)
	return olc(t, px)

static func yaz_orta(c: CanvasItem, metin: String, orta: Vector2, px: int, fg: Color, bg: Color) -> void:
	px = maxi(px, MIN_PX)
	yaz(c, metin, Vector2(orta.x - olc(metin, px) * 0.5, orta.y - yuk(px) * 0.5), px, fg, bg)

static func kutu(c: CanvasItem, r: Rect2, bg: Color, kose := 5.0, kenar := Color(0, 0, 0, 0), kenar_kal := 1.0) -> void:
	if _sb == null:
		_sb = StyleBoxFlat.new()
		_sb.anti_aliasing = true
	_sb.bg_color = bg
	_sb.set_corner_radius_all(int(kose))
	_sb.set_border_width_all(int(kenar_kal) if kenar.a > 0.0 else 0)
	_sb.border_color = kenar
	c.draw_style_box(_sb, r)

## Plakalı yazı: plaka sol-üst köşesi verilir, plaka dikdörtgenini döner.
static func plaka(c: CanvasItem, metin: String, pos: Vector2, px: int, fg: Color, bg: Color, pad := Vector2(6, 2), kose := 4.0, maxw := 0.0, kenar := Color(0, 0, 0, 0)) -> Rect2:
	px = maxi(px, MIN_PX)
	var t := kisalt(metin, px, maxw)
	var w := olc(t, px) + pad.x * 2.0
	var h := yuk(px) + pad.y * 2.0
	var r := Rect2(pos, Vector2(w, h))
	kutu(c, r, bg, kose, kenar)
	yaz(c, t, pos + pad, px, fg, bg)
	return r

# ---------------------------------------------------------------- ikonlar
## tip: play dots unlem tik z ay x pin yukari asagi geri. m: merkez, s: yarı boyut. zemin: ay ve oyuk için.
static func ikon(c: CanvasItem, tip: String, m: Vector2, s: float, renk: Color, zemin := Color(0, 0, 0, 0)) -> void:
	match tip:
		"play":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-s * 0.6, -s), m + Vector2(s * 0.95, 0), m + Vector2(-s * 0.6, s)]), renk)
		"dots":
			for i in 3:
				c.draw_circle(m + Vector2((i - 1) * s * 0.78, s * 0.3), s * 0.27, renk)
		"unlem":
			c.draw_rect(Rect2(m + Vector2(-s * 0.2, -s), Vector2(s * 0.4, s * 1.2)), renk)
			c.draw_circle(m + Vector2(0, s * 0.78), s * 0.26, renk)
		"tik":
			c.draw_polyline(PackedVector2Array([m + Vector2(-s * 0.85, 0.1 * s), m + Vector2(-s * 0.25, s * 0.65), m + Vector2(s * 0.9, -s * 0.7)]), renk, maxf(2.0, s * 0.34), true)
		"z":
			c.draw_polyline(PackedVector2Array([m + Vector2(-s * 0.6, -s * 0.7), m + Vector2(s * 0.6, -s * 0.7), m + Vector2(-s * 0.6, s * 0.7), m + Vector2(s * 0.6, s * 0.7)]), renk, maxf(2.0, s * 0.32), true)
		"ay":
			c.draw_circle(m, s * 0.9, renk)
			c.draw_circle(m + Vector2(s * 0.5, -s * 0.3), s * 0.78, zemin if zemin.a > 0.0 else Color("cdc8e0"))
		"x":
			c.draw_line(m + Vector2(-s, -s), m + Vector2(s, s), renk, maxf(2.0, s * 0.3), true)
			c.draw_line(m + Vector2(-s, s), m + Vector2(s, -s), renk, maxf(2.0, s * 0.3), true)
		"min":
			c.draw_line(m + Vector2(-s, 0), m + Vector2(s, 0), renk, maxf(2.0, s * 0.3), true)
		"pin":
			c.draw_circle(m + Vector2(0, -s * 0.35), s * 0.62, renk)
			c.draw_line(m + Vector2(0, s * 0.1), m + Vector2(0, s * 1.0), renk, maxf(2.0, s * 0.28), true)
			c.draw_rect(Rect2(m + Vector2(-s * 0.85, -s * 0.15), Vector2(s * 1.7, s * 0.3)), renk)
		"yukari":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 0.8), m + Vector2(s, s * 0.7), m + Vector2(-s, s * 0.7)]), renk)
		"asagi":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, s * 0.8), m + Vector2(s, -s * 0.7), m + Vector2(-s, -s * 0.7)]), renk)
		"geri":
			c.draw_polyline(PackedVector2Array([m + Vector2(s * 0.5, -s), m + Vector2(-s * 0.5, 0), m + Vector2(s * 0.5, s)]), renk, maxf(2.0, s * 0.32), true)
		"serit":
			# ince hap + sol tutamaç noktaları (zemin: noktaların rengi)
			var zc := zemin if zemin.a > 0.0 else Color("171b2b")
			c.draw_rect(Rect2(m + Vector2(-s * 1.25, -s * 0.5), Vector2(s * 2.5, s)), renk)
			c.draw_circle(m + Vector2(-s * 0.85, -s * 0.2), s * 0.12, zc)
			c.draw_circle(m + Vector2(-s * 0.85, s * 0.2), s * 0.12, zc)
			c.draw_rect(Rect2(m + Vector2(-s * 0.45, -s * 0.12), Vector2(s * 1.4, s * 0.24)), zc)
		"zil":
			c.draw_circle(m + Vector2(0, -s * 0.95), s * 0.18, renk)
			c.draw_circle(m + Vector2(0, -s * 0.2), s * 0.72, renk)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-s * 0.72, -s * 0.2), m + Vector2(s * 0.72, -s * 0.2), m + Vector2(s * 1.0, s * 0.55), m + Vector2(-s * 1.0, s * 0.55)]), renk)
			c.draw_circle(m + Vector2(0, s * 0.85), s * 0.26, renk)
		"ev":
			var ze := zemin if zemin.a > 0.0 else Color("171b2b")
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-s * 1.05, -s * 0.05), m + Vector2(0, -s), m + Vector2(s * 1.05, -s * 0.05)]), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.72, -s * 0.05), Vector2(s * 1.44, s * 1.0)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.2, s * 0.3), Vector2(s * 0.4, s * 0.65)), ze)
		"kisi":
			c.draw_circle(m + Vector2(0, -s * 0.45), s * 0.42, renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.6, s * 0.1), Vector2(s * 1.2, s * 0.85)), renk)
		"cubuk":   # v8: üç çubuklu grafik (Puantaj)
			for i in 3:
				var bh: float = s * (0.9 + 0.55 * float([0.0, 1.0, 0.45][i]))
				c.draw_rect(Rect2(m + Vector2(-s * 1.0 + i * s * 0.72, s * 0.95 - bh), Vector2(s * 0.52, bh)), renk)
		"agac":    # v10.2b: ekip ağacı (üstte bir kutu, altında iki kutu, bağ çizgileri)
			c.draw_rect(Rect2(m + Vector2(-s * 0.35, -s * 0.95), Vector2(s * 0.7, s * 0.6)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.06, -s * 0.35), Vector2(s * 0.12, s * 0.4)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.7, s * 0.0), Vector2(s * 1.4, s * 0.12)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.76, s * 0.0), Vector2(s * 0.12, s * 0.35)), renk)
			c.draw_rect(Rect2(m + Vector2(s * 0.64, s * 0.0), Vector2(s * 0.12, s * 0.35)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 1.05, s * 0.35), Vector2(s * 0.7, s * 0.6)), renk)
			c.draw_rect(Rect2(m + Vector2(s * 0.35, s * 0.35), Vector2(s * 0.7, s * 0.6)), renk)
		"alev":    # v8: alev (haldır huldur)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 1.05), m + Vector2(s * 0.55, -s * 0.3), m + Vector2(s * 0.85, s * 0.3), m + Vector2(s * 0.5, s * 0.9),
				m + Vector2(-s * 0.5, s * 0.9), m + Vector2(-s * 0.85, s * 0.25), m + Vector2(-s * 0.45, -s * 0.35), m + Vector2(-s * 0.15, -s * 0.05)]), renk)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s * 0.1), m + Vector2(s * 0.4, s * 0.45), m + Vector2(s * 0.25, s * 0.85), m + Vector2(-s * 0.25, s * 0.85), m + Vector2(-s * 0.4, s * 0.4)]), Color("ffe27a"))
		"kum":     # v8b: kum saati (bekliyor)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-s * 0.7, -s * 0.9), m + Vector2(s * 0.7, -s * 0.9), m + Vector2(0, -s * 0.05)]), renk)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, s * 0.05), m + Vector2(s * 0.7, s * 0.9), m + Vector2(-s * 0.7, s * 0.9)]), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.85, -s * 1.05), Vector2(s * 1.7, s * 0.22)), renk)
			c.draw_rect(Rect2(m + Vector2(-s * 0.85, s * 0.83), Vector2(s * 1.7, s * 0.22)), renk)
		"yildiz":  # v8: Ayın çalışanı
			var pts := PackedVector2Array()
			for i in 10:
				var r := s if i % 2 == 0 else s * 0.45
				var a := -PI * 0.5 + i * PI / 5.0
				pts.append(m + Vector2(cos(a), sin(a)) * r)
			c.draw_colored_polygon(pts, renk)

## Durum çipi: [ikon] Kelime. Çip dikdörtgenini döner. Çip rengi üstünde yazı rengi parlaklığa göre seçilir.
static func cip(c: CanvasItem, d: String, pos: Vector2, px := 12, yalniz_ikon := false) -> Rect2:
	px = maxi(px, MIN_PX)
	var dd := durum(d)
	var bg: Color = dd["renk"]
	var fg := yazi_rengi(bg)
	var ik := px * 0.42
	var w := px * 1.3
	if not yalniz_ikon:
		w += olc(String(dd["ad"]), px) + 6.0
	var h := yuk(px) + 4.0
	var r := Rect2(pos, Vector2(w, h))
	kutu(c, r, bg, h * 0.5)
	ikon(c, String(dd["ikon"]), pos + Vector2(px * 0.75, h * 0.5), ik, fg, bg)
	if not yalniz_ikon:
		yaz(c, String(dd["ad"]), pos + Vector2(px * 1.3 + 2.0, 2.0), px, fg, bg)
	return r

static var _rx: Array = []

static func _rxler() -> Array:
	if _rx.is_empty():
		for kalip in ["!?\\[([^\\]]*)\\]\\([^)]*\\)", "!?\\[([^\\]]*)\\]\\([^)]*$", "https?://\\S+", "(^|\\s)#{1,6}\\s+", "(^|\\s)>\\s+", "~~"]:
			var r := RegEx.new()
			r.compile(kalip)
			_rx.append(r)
	return _rx

## Markdown işaretlerini, bağlantıları ([metin](url) -> metin; yarım kalmış olanlar dahil), **, `, #, baştaki "- " temizler.
## Görünen bütün metinler buradan geçer (idempotent).
static func duz(metin: String) -> String:
	var s := metin.replace("\n", " ").replace("\r", " ").replace("\t", " ")
	var rx := _rxler()
	s = (rx[0] as RegEx).sub(s, "$1", true)
	s = (rx[1] as RegEx).sub(s, "$1", true)
	s = (rx[2] as RegEx).sub(s, "", true)
	s = (rx[3] as RegEx).sub(s, "$1", true)
	s = (rx[4] as RegEx).sub(s, "$1", true)
	s = (rx[5] as RegEx).sub(s, "", true)
	s = s.replace("**", "").replace("`", "").replace("__", "")
	while s.find("  ") >= 0:
		s = s.replace("  ", " ")
	s = s.strip_edges()
	while s.begins_with("#") or s.begins_with("-") or s.begins_with("*") or s.begins_with(">") or s.begins_with(" "):
		s = s.substr(1)
	s = s.replace(" - ", " · ").replace(" # ", " ")
	return s.strip_edges()

## v9.6 R2: satır sonlarını korur. Her satır `duz` ile temizlenir, ardışık boş satırlar teke iner,
## madde satırları (`- `, `* `, `• `, `1. `, `1) `) "• " ile başlar. Yalnız Detay "son mesaj" için; diğer yerler `duz` kullanır.
static var _rx_mad2: RegEx

static func duz_satirli(metin: String) -> String:
	if _rx_mad2 == null:
		_rx_mad2 = RegEx.new()
		_rx_mad2.compile("^\\s*(?:[-*\\x{2022}]|\\d{1,3}[.)])\\s+(.*)$")
	var out: Array = []
	var bos := true   # baştaki boş satırlar atılır
	for ham in metin.replace("\r", "").split("\n"):
		var l := String(ham)
		var mt := _rx_mad2.search(l)
		var madde := mt != null
		if madde:
			l = mt.get_string(1)
		l = duz(l)
		if l == "":
			if not bos:
				out.append("")
				bos = true
			continue
		out.append(("• " + l) if madde else l)
		bos = false
	while not out.is_empty() and String(out[-1]) == "":
		out.pop_back()
	return "\n".join(out)

## Sözcük sınırında kısaltır (en fazla n karakter, sığmazsa "…").
static func kisalt_sozcuk(metin: String, n: int) -> String:
	var s := metin.strip_edges()
	if s.length() <= n:
		return s
	var kes := s.substr(0, n)
	var son := maxi(kes.rfind(" "), kes.rfind("\n"))
	if son > n / 2:
		kes = kes.substr(0, son)
	return kes.strip_edges().trim_suffix(",").trim_suffix(";").trim_suffix(":") + "…"

static var _rx_madde: RegEx

## İlk TAM cümle (. ! ? ve ardından boşluk/son). Sürüm numaralarındaki (v9.4.4), parantez içindeki ve "1." gibi sıra
## numarasındaki noktaya takılmaz. ":" yalnız giriş cümlesini bitirir (ardından madde listesi ya da metin sonu gelirse);
## madde parçaları ("· a · b", "- a") hiç gösterilmez. Sığmazsa sözcük sınırında "…" (en_cok karakter).
static func ilk_cumle(metin: String, en_cok := 140) -> String:
	if _rx_madde == null:
		_rx_madde = RegEx.new()
		_rx_madde.compile("\\n[ \\t]*(?:[-*•]|\\d+[.)])[ \\t]+")
	var ham := metin.replace("\r\n", "\n")
	ham = _rx_madde.sub(ham, " \u0001 ", true)   # satır başı maddeler işaretlenir (duz boşluğa çevirmeden önce)
	var s := duz(ham)
	var cut := s.find("\u0001")
	if cut >= 0:
		s = s.substr(0, cut).strip_edges()
	var derin := 0
	for i in s.length():
		var ch := s[i]
		if ch == "(" or ch == "[":
			derin += 1
		elif (ch == ")" or ch == "]") and derin > 0:
			derin -= 1
		if derin > 0:
			continue
		var son_mu := i + 1 >= s.length()
		if ch in ".!?" and (son_mu or s[i + 1] == " "):
			if ch == "." and _sira_no_mu(s, i):
				continue
			s = s.substr(0, i + (0 if ch == "." else 1))
			break
		if ch == ":" and (son_mu or s.substr(i + 1, 3) == " · "):
			s = s.substr(0, i)
			break
	s = s.strip_edges()
	var p := s.find(" · ")
	if p > 0 and s.substr(0, p).ends_with(":"):
		s = s.substr(0, p - 1)
	return kisalt_sozcuk(s, en_cok)

## "1." / "12." gibi yalnız rakamdan oluşan sıra numarası mı (cümle sonu sayılmaz)?
static func _sira_no_mu(s: String, i: int) -> bool:
	var j := i - 1
	while j >= 0 and s[j] >= "0" and s[j] <= "9":
		j -= 1
	return j < i - 1 and (j < 0 or s[j] == " ")

## İlk n sözcük.
static func ilk_sozcukler(metin: String, n: int) -> String:
	var p := duz(metin).split(" ", false)
	if p.size() <= n:
		return " ".join(p)
	return " ".join(p.slice(0, n)) + "…"

# ---------------------------------------------------------------- şirket rengi (her yerde aynı)
const SIRKET_PALET := [
	Color("e2573f"), Color("3a8ae0"), Color("2aa57c"), Color("8656d2"),
	Color("e6a620"), Color("e0509f"), Color("1fa7b8"), Color("5d6f8c"),
]
const SIRKET_SABIT := {"Fluff Frenzy": 0, "Overtime Studio": 1, "MarketSuite": 2, "Merkez": 3, "Uğrak": 4, "Makine": 5, "atlas": 6}   # dil: yok

## v9.6: kullanıcının "Ofisini düzenle"de seçtiği kat rengi (ayar "renkler" {şirket: palet sırası}); AyarKaynak.surum değişince yeniden okunur.
static var _renk_elle: Dictionary = {}
static var _renk_surum := -1

static func sirket_renk(ad: String) -> Color:
	if _renk_surum != AyarKaynak.surum:
		_renk_surum = AyarKaynak.surum
		_renk_elle = AyarKaynak.sozluk("renkler")
	if _renk_elle.has(ad):
		return SIRKET_PALET[clampi(int(_renk_elle[ad]), 0, SIRKET_PALET.size() - 1)]
	if SIRKET_SABIT.has(ad):
		return SIRKET_PALET[int(SIRKET_SABIT[ad])]
	return SIRKET_PALET[absi(ad.hash()) % SIRKET_PALET.size()]

## Şirket renginin koyu zemin üstünde okunur (>=4.5) açık tonu: şirket adı yazısı için.
static func sirket_yazi(ad: String, zemin := KOYU) -> Color:
	var c := sirket_renk(ad)
	var n := 0
	while oran(c, zemin) < 4.5 and n < 12:
		c = c.lightened(0.12)
		n += 1
	return c

# ---------------------------------------------------------------- v9.5b: özel metinli çip ve bağlam etiketi
## Durum çipi, ama kelime yerine verilen metin (ör. "Seni bekliyor · 14 dk") ve isteğe bağlı çip rengi. Çip dikdörtgenini döner.
## `dd` dışı durum kimliğinden ikon alınır; `ciz` false ise yalnız ölçer.
static func cip_metin(c: CanvasItem, d: String, metin: String, pos: Vector2, px := 12, renk := Color(0, 0, 0, 0), maxw := 0.0, ciz := true) -> Rect2:
	px = maxi(px, MIN_PX)
	var dd := durum(d)
	var bg: Color = renk if renk.a > 0.0 else dd["renk"]
	var fg := yazi_rengi(bg)
	var h := yuk(px) + 4.0
	var on := px * 1.3 + 2.0
	var t := kisalt(metin, px, maxw - on - 6.0) if maxw > 0.0 else metin
	var r := Rect2(pos, Vector2(on + olc(t, px) + 6.0, h))
	if ciz:
		kutu(c, r, bg, h * 0.5)
		ikon(c, String(dd["ikon"]), pos + Vector2(px * 0.75, h * 0.5), px * 0.42, fg, bg)
		yaz(c, t, pos + Vector2(on, 2.0), px, fg, bg)
	return r

## Bağlam halkası + kısa metin ("≈312k"); sağ kenara hizalı (sag_x). Zemin `bg` (kontrast ölçümü). Kapladığı Rect2'yi döner, bağlam boşsa Rect2().
static func baglam_rozeti(c: CanvasItem, b: Dictionary, sag_x: float, y: float, px: int, bg: Color, fg := Color.WHITE) -> Rect2:
	if b.is_empty():
		return Rect2()
	var t := Bekleme.token_metni(int(b.get("token", 0)))
	var tw := olc(t, px)
	var h := yuk(px)
	var rr := 6.0
	var w := rr * 2.0 + 5.0 + tw
	var r := Rect2(sag_x - w, y, w, h)
	Bekleme.halka_ciz(c, Vector2(r.position.x + rr, y + h * 0.5), rr - 1.0, b, 2.2)
	yaz(c, t, Vector2(r.position.x + rr * 2.0 + 5.0, y), px, fg, bg)
	return r
const ARKA_PLAN_METIN := "arka planda komut çalışıyor"   # dil: yok (kaynak; çizimde Yazi.arka_plan())
static func arka_plan() -> String:
	return Dil.t(ARKA_PLAN_METIN)

## Sağlayıcı rozeti (Claude / Gemini / Codex / OpenCode): tek renkli küçük plaka; `ciz` false ise yalnız ölçer.
static func saglayici_rozeti(c: CanvasItem, provider: String, pos: Vector2, px := 11, kisalt_ad := true, ciz := true) -> Rect2:
	var st: Dictionary = Modeller.PROVIDER_STIL.get(provider, {})
	if st.is_empty():
		return Rect2()
	px = maxi(px, MIN_PX)
	var metin := String(st["kisa"] if kisalt_ad else st["etiket"])
	var bg: Color = st["renk"]
	var fg := yazi_rengi(bg)
	var h := yuk(px) + 2.0
	var r := Rect2(pos, Vector2(olc(metin, px) + 10.0, h))
	if ciz:
		kutu(c, r, bg, 5.0, bg.lightened(0.25), 1.0)
		yaz(c, metin, pos + Vector2(5.0, 1.0), px, fg, bg)
	return r
