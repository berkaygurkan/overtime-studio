class_name Logo
extends RefCounted
## v9.2 A2: şirket logosu, 8-bit.
## Kaynak: ayarlar.json "logolar" {şirket: yol} -> proje klasöründe (derinlik <= 3; .godot, node_modules, build, .git, _yedek*, addons hariç)
##   project.godot config/icon -> adı logo* / icon* / favicon* / simge* olan png/svg/webp/jpg.
## Dönüşüm (`sekizli`): alfa sınır kutusuna kırp (düz zeminli opak görüntüde kenardan zemin rengi silinir) -> uzun kenar 30 px (alan ortalamalı küçültme)
##   -> en çok 11 renk (median-cut) -> alfa 0/1 eşik -> 1 px koyu dış çizgi => 32x32 doku, en çok 12 renk (11 + çizgi).
## Kaynak yoksa `rozet`: şirket renginde 32x32 yuvarlak köşeli rozet + baş harfler (5x7 piksel font, en çok 3 harf).
## Önbellek: user://logolar/<şirket-hash>.png + .json (kaynak yolu + mtime değişince yeniden üretilir; en çok 24 saatte bir kaynak yeniden aranır).
## Test modunda (OFIS_TEST=1) önbellek %TEMP%/overtime_logo_test altına yazılır. Proje klasörüne ASLA yazılmaz.

const BOYUT := 32
const ICERIK := 30
const MAX_RENK := 11
const CIZGI := Color(0.09, 0.10, 0.14, 1.0)
const ARAMA_SINIRI := 3500                 # tek kaynak aramasında bakılan en çok dosya/klasör girdisi
const ARAMA_OMRU := 24.0 * 3600.0
const ATLA := ["node_modules", "build", "addons", "dist", "export", "exports"]
const ARAMA_SURUM := 3   ## arama kuralı değişince ++ (önbellekteki eski kaynak seçimi geçersiz olur)
const ONEKLER := ["logo", "icon", "favicon", "simge"]
const UZANTILAR := ["png", "svg", "webp", "jpg", "jpeg"]

static var onbellek_dizin := ""            ## boşsa otomatik (user://logolar ya da test modunda %TEMP%)
static var _ayar_okundu := false
static var _logolar: Dictionary = {}       ## şirket -> yol (ayarlar.json)
static var _klasorler: Dictionary = {}     ## şirket -> proje klasörü (ayarlar.json "proje_klasoru")
static var _mem: Dictionary = {}           ## anahtar -> sonuç
static var _ayar_surum := -1               ## v9.6: AyarKaynak.surum izleme


static func ayar_yukle(zorla := false) -> void:
	if _ayar_okundu and not zorla:
		return
	_ayar_okundu = true
	_logolar = {}
	_klasorler = {}
	for yol in AyarKaynak.dosyalar():
		if not FileAccess.file_exists(yol):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
		if d is Dictionary:
			if d.get("logolar") is Dictionary:
				for k in d["logolar"]:
					_logolar[String(k)] = String(d["logolar"][k])
			if d.get("proje_klasoru") is Dictionary:
				for k in d["proje_klasoru"]:
					_klasorler[String(k)] = String(d["proje_klasoru"][k])


static func onbellek_yolu() -> String:
	if onbellek_dizin != "":
		return onbellek_dizin
	if OS.get_environment("OFIS_TEST") == "1":
		return PlatformYol.gecici() + "/overtime_logo_test"
	return "user://logolar"


# ---------------------------------------------------------------- kaynak arama
## Proje klasöründe logo kaynağı (mutlak yol) ya da "".
static func kaynak_bul(klasor: String) -> String:
	var k := klasor.replace("\\", "/").trim_suffix("/")
	if not ProjeKimlik.gercek_yol_mu(k) or not DirAccess.dir_exists_absolute(k):
		return ""
	var gd := k + "/project.godot"
	if FileAccess.file_exists(gd):
		for satir in FileAccess.get_file_as_string(gd).split("\n"):
			var s := satir.strip_edges()
			if s.begins_with("config/icon="):
				var v := s.substr(12).strip_edges().trim_prefix("\"").trim_suffix("\"")
				if v.begins_with("res://"):
					var y := k + "/" + v.substr(6)
					if FileAccess.file_exists(y) and String(y.get_extension()).to_lower() in UZANTILAR and not varsayilan_godot(y):
						return y
	var adaylar: Array = []   # {yol, derinlik, onek, uzanti, boyut}
	var sayac := [0]
	_tara(k, 0, adaylar, sayac)
	if adaylar.is_empty():
		return ""
	adaylar.sort_custom(func(a, b):
		if a["onek"] != b["onek"]:   # "logo*" her zaman "icon*"tan önce (derinlikten bağımsız)
			return a["onek"] < b["onek"]
		if a["derinlik"] != b["derinlik"]:
			return a["derinlik"] < b["derinlik"]
		if a["uzanti"] != b["uzanti"]:
			return a["uzanti"] < b["uzanti"]
		return a["boyut"] > b["boyut"])
	return String(adaylar[0]["yol"])


## Godot'nun yeni projede verdiği varsayılan simge (mavi robot) proje logosu sayılmaz.
static func varsayilan_godot(y: String) -> bool:
	if String(y.get_extension()).to_lower() != "svg":
		return false
	var f := FileAccess.open(y, FileAccess.READ)
	if f == null or f.get_length() > 4000:
		return false
	return f.get_as_text().to_lower().contains("478cbf")


static func _tara(dir: String, derinlik: int, out: Array, sayac: Array) -> void:
	if derinlik > 3 or sayac[0] > ARAMA_SINIRI:
		return
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		sayac[0] += 1
		var ad := f.to_lower()
		var uz := ad.get_extension()
		if not (uz in UZANTILAR):
			continue
		var oi := -1
		for i in ONEKLER.size():
			if ad.begins_with(ONEKLER[i]):
				oi = i
				break
		if oi < 0:
			continue
		var y := dir + "/" + f
		if varsayilan_godot(y):
			continue
		var f2 := FileAccess.open(y, FileAccess.READ)
		var boyut := f2.get_length() if f2 != null else 0
		out.append({"yol": y, "derinlik": derinlik, "onek": oi, "uzanti": UZANTILAR.find(uz), "boyut": boyut})
	if derinlik == 3:
		return
	for d in da.get_directories():
		sayac[0] += 1
		var dl := d.to_lower()
		if d.begins_with(".") or d.begins_with("_yedek") or dl.begins_with("_yedek") or (dl in ATLA):
			continue
		_tara(dir + "/" + d, derinlik + 1, out, sayac)


# ---------------------------------------------------------------- görüntü yükleme + 8-bit dönüşüm
static func _svg_hazirla(b: PackedByteArray) -> PackedByteArray:
	var txt := b.get_string_from_utf8()
	var rx := RegEx.new()
	rx.compile("(?is)<svg\\b([^>]*)>")
	var m := rx.search(txt)
	if m == null:
		return b
	var attrs := m.get_string(1)
	var rw := RegEx.new()
	rw.compile("(?is)\\bwidth\\s*=\\s*[\"']([^\"']+)[\"']")
	var rh := RegEx.new()
	rh.compile("(?is)\\bheight\\s*=\\s*[\"']([^\"']+)[\"']")
	var mw := rw.search(attrs)
	var mh := rh.search(attrs)
	var w_ok := mw != null and not mw.get_string(1).contains("%") and mw.get_string(1).to_float() > 0.0
	var h_ok := mh != null and not mh.get_string(1).contains("%") and mh.get_string(1).to_float() > 0.0
	if w_ok and h_ok:
		return b
	var nw := 128.0
	var nh := 128.0
	var rv := RegEx.new()
	rv.compile("(?is)\\bviewBox\\s*=\\s*[\"']\\s*[0-9.+-]+\\s+[0-9.+-]+\\s+([0-9.+]+)\\s+([0-9.+]+)\\s*[\"']")
	var mv := rv.search(attrs)
	if mv != null:
		var vw := mv.get_string(1).to_float()
		var vh := mv.get_string(2).to_float()
		if vw > 0.0 and vh > 0.0:
			var s := 128.0 / maxf(vw, vh)
			nw = maxf(1.0, roundf(vw * s))
			nh = maxf(1.0, roundf(vh * s))
	var yeni_attrs := attrs
	if mw != null:
		yeni_attrs = rw.sub(yeni_attrs, "width=\"%d\"" % int(nw), false)
	else:
		yeni_attrs += " width=\"%d\"" % int(nw)
	if mh != null:
		yeni_attrs = rh.sub(yeni_attrs, "height=\"%d\"" % int(nh), false)
	else:
		yeni_attrs += " height=\"%d\"" % int(nh)
	var out := txt.substr(0, m.get_start()) + "<svg" + yeni_attrs + ">" + txt.substr(m.get_end())
	return out.to_utf8_buffer()


static func goruntu_yukle(yol: String) -> Image:
	var img: Image = null
	var uz := yol.get_extension().to_lower()
	if uz == "svg":
		img = Image.new()
		var b := _svg_hazirla(FileAccess.get_file_as_bytes(yol))
		var hata: int = img.load_svg_from_buffer(b, 1.0)
		if hata == OK and maxi(img.get_width(), img.get_height()) > 0 and maxi(img.get_width(), img.get_height()) < 64:
			hata = img.load_svg_from_buffer(b, 4.0)
		if hata != OK or img.is_empty() or maxi(img.get_width(), img.get_height()) > 8192:
			return null
	else:
		img = Image.load_from_file(yol)
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


## Herhangi bir RGBA görüntüyü 32x32, <= 12 renkli, alfa 0/1 piksel-art'a çevirir (girdiye dokunmaz).
static func sekizli(kaynak: Image) -> Image:
	var img := kaynak.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	_zemin_sil(img)
	var kutu := _alfa_kutusu(img)
	if kutu.size.x < 1 or kutu.size.y < 1:
		return rozet("?", Color("5a6275"))
	img = img.get_region(kutu)
	var w := img.get_width()
	var h := img.get_height()
	var olcek := float(ICERIK) / float(maxi(w, h))
	var nw := maxi(1, int(round(w * olcek)))
	var nh := maxi(1, int(round(h * olcek)))
	if olcek < 1.0:
		img.fix_alpha_edges()
		img.resize(nw, nh, Image.INTERPOLATE_TRILINEAR)
	else:
		img.resize(nw, nh, Image.INTERPOLATE_NEAREST)
	# alfa eşiği + renk toplama
	var renkler: Array = []
	for y in nh:
		for x in nw:
			var c := img.get_pixel(x, y)
			if c.a >= 0.5:
				renkler.append(Color(c.r, c.g, c.b, 1.0))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var palet := _median_cut(renkler, MAX_RENK)
	var tuval := Image.create(BOYUT, BOYUT, false, Image.FORMAT_RGBA8)
	tuval.fill(Color(0, 0, 0, 0))
	var ox := (BOYUT - nw) / 2
	var oy := (BOYUT - nh) / 2
	for y in nh:
		for x in nw:
			var c := img.get_pixel(x, y)
			if c.a >= 0.5:
				tuval.set_pixel(ox + x, oy + y, _en_yakin(palet, c))
	return _cizgi(tuval)


## Kenarları aynı düz renkte olan OPAK görüntüde (jpg/ikon zemini) kenardan taşan zemin rengi şeffaflaştırılır.
static func _zemin_sil(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var seffaf := 0
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a < 0.5:
				seffaf += 1
				if seffaf > (w * h) / 50:
					return   # zaten şeffaf alanı var
	var kose := [img.get_pixel(0, 0), img.get_pixel(w - 1, 0), img.get_pixel(0, h - 1), img.get_pixel(w - 1, h - 1)]
	var ref: Color = kose[0]
	var ayni := 0
	for c in kose:
		if _renk_uzak(c, ref) < 0.08:
			ayni += 1
	if ayni < 3:
		return
	var gor := PackedByteArray()
	gor.resize(w * h)
	var kuyruk: Array = []
	for x in w:
		kuyruk.append(Vector2i(x, 0))
		kuyruk.append(Vector2i(x, h - 1))
	for y in h:
		kuyruk.append(Vector2i(0, y))
		kuyruk.append(Vector2i(w - 1, y))
	while not kuyruk.is_empty():
		var p: Vector2i = kuyruk.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or gor[p.y * w + p.x] == 1:
			continue
		if _renk_uzak(img.get_pixel(p.x, p.y), ref) > 0.12:
			continue
		gor[p.y * w + p.x] = 1
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		kuyruk.append(Vector2i(p.x + 1, p.y))
		kuyruk.append(Vector2i(p.x - 1, p.y))
		kuyruk.append(Vector2i(p.x, p.y + 1))
		kuyruk.append(Vector2i(p.x, p.y - 1))


static func _renk_uzak(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func _alfa_kutusu(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := w
	var y0 := h
	var x1 := -1
	var y1 := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a >= 0.1:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


static func _median_cut(renkler: Array, n: int) -> Array:
	if renkler.is_empty():
		return [Color.WHITE]
	var kutular: Array = [renkler]
	while kutular.size() < n:
		var en := -1
		var en_aralik := 0.0
		var en_kanal := 0
		for i in kutular.size():
			var kt: Array = kutular[i]
			if kt.size() < 2:
				continue
			for ch in 3:
				var lo := 1.0
				var hi := 0.0
				for c in kt:
					lo = minf(lo, c[ch])
					hi = maxf(hi, c[ch])
				if hi - lo > en_aralik:
					en_aralik = hi - lo
					en = i
					en_kanal = ch
		if en < 0 or en_aralik < 0.02:
			break
		var kt: Array = kutular[en]
		var ch := en_kanal
		kt.sort_custom(func(a, b): return a[ch] < b[ch])
		var yarim := kt.size() / 2
		kutular[en] = kt.slice(0, yarim)
		kutular.append(kt.slice(yarim))
	var palet: Array = []
	for kt in kutular:
		var r := 0.0
		var g := 0.0
		var b := 0.0
		for c in kt:
			r += c.r
			g += c.g
			b += c.b
		var m := float(maxi(kt.size(), 1))
		palet.append(Color(snappedf(r / m, 1.0 / 255.0), snappedf(g / m, 1.0 / 255.0), snappedf(b / m, 1.0 / 255.0), 1.0))
	return palet


static func _en_yakin(palet: Array, c: Color) -> Color:
	var en: Color = palet[0]
	var d := 1e9
	for p in palet:
		var u: float = (p.r - c.r) * (p.r - c.r) + (p.g - c.g) * (p.g - c.g) + (p.b - c.b) * (p.b - c.b)
		if u < d:
			d = u
			en = p
	return en


## Opak piksellerin dışına (4 komşu) 1 px koyu çizgi.
static func _cizgi(tuval: Image) -> Image:
	var sonuc := tuval.duplicate() as Image
	for y in BOYUT:
		for x in BOYUT:
			if tuval.get_pixel(x, y).a >= 0.5:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < BOYUT and q.y < BOYUT and tuval.get_pixel(q.x, q.y).a >= 0.5:
					sonuc.set_pixel(x, y, CIZGI)
					break
	return sonuc


# ---------------------------------------------------------------- rozet (addan)
## 5x7 piksel font (A-Z, 0-9, &). Her satır 5 karakter.
const FONT := {
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
	"C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
	"G": ["01110", "10001", "10000", "10111", "10001", "10001", "01111"],
	"H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
	"I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
	"J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
	"K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
	"N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
	"V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
	"W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
	"X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
	"Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
	"3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
	"&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
}


## Türkçe harfler ASCII'ye katlanır (Ğ->G, Ü->U, Ş->S, İ->I, Ö->O, Ç->C).
static func _katla(c: String) -> String:
	return {"Ğ": "G", "Ü": "U", "Ş": "S", "İ": "I", "Ö": "O", "Ç": "C", "ğ": "G", "ü": "U", "ş": "S", "ı": "I", "ö": "O", "ç": "C", "i": "I"}.get(c, c.to_upper())   # dil: yok


## Baş harfler (en çok 3): her sözcüğün ilk harfi, "&" kalır; tek sözcük ve içinde büyük harf varsa o harfler (MarketSuite -> MS).
static func bas_harfler(ad: String) -> String:
	var sonuc := ""
	var sozcukler := ad.strip_edges().split(" ", false)
	if sozcukler.size() == 1:
		var w: String = sozcukler[0]
		for i in w.length():
			var ch := w[i]
			if ch != ch.to_lower() and ch == ch.to_upper():
				sonuc += _katla(ch)
		if sonuc.length() < 2:
			sonuc = _katla(w[0]) if w.length() > 0 else "?"
	else:
		for w in sozcukler:
			var ch: String = String(w)[0]
			if ch == "&" or ch.to_lower() != ch.to_upper() or ch.is_valid_int():
				sonuc += _katla(ch)
	var temiz := ""
	for i in sonuc.length():
		if FONT.has(sonuc[i]):
			temiz += sonuc[i]
	return temiz.substr(0, 3) if temiz != "" else "?"


## Şirket renginde 32x32 rozet + baş harfler (1 harf 3x, 2 harf 2x, 3 harf 1x piksel).
static func rozet(ad: String, renk: Color) -> Image:
	var img := Image.create(BOYUT, BOYUT, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dolgu := Color(renk.r, renk.g, renk.b, 1.0)
	var kenar := dolgu.darkened(0.45)
	for y in range(1, BOYUT - 1):
		for x in range(1, BOYUT - 1):
			var kose := (x < 4 or x > BOYUT - 5) and (y < 4 or y > BOYUT - 5)
			if kose:
				var cx := 4.0 if x < 4 else float(BOYUT - 5)
				var cy := 4.0 if y < 4 else float(BOYUT - 5)
				if Vector2(x - cx, y - cy).length() > 3.6:
					continue
			var ic := x > 2 and y > 2 and x < BOYUT - 3 and y < BOYUT - 3
			img.set_pixel(x, y, dolgu if ic else kenar)
	var lum := 0.299 * dolgu.r + 0.587 * dolgu.g + 0.114 * dolgu.b
	var yazi := Color("fdfdfd") if lum < 0.55 else Color("1b1e28")
	var m := bas_harfler(ad)
	if m == "" or m == "?" or not FONT.has(m[0]):
		m = "O"
	if m.length() >= 2 and m.replace("O", "") == "":   # v9.5: "OO" sıfır sıfır gibi okunuyordu: tek geniş yuvarlak "O" halkası
		_halka_o(img, yazi)
		return img
	var olcek := 3 if m.length() == 1 else (2 if m.length() == 2 else 1)
	var gw := 5 * olcek
	var toplam := m.length() * gw + (m.length() - 1) * (2 if olcek > 1 else 1)
	var x0 := (BOYUT - toplam) / 2
	var y0 := (BOYUT - 7 * olcek) / 2
	for i in m.length():
		if not FONT.has(m[i]):
			continue
		var g: Array = FONT[m[i]]
		for r in 7:
			for c in 5:
				if String(g[r])[c] == "1":
					for dy in olcek:
						for dx in olcek:
							img.set_pixel(x0 + c * olcek + dx, y0 + r * olcek + dy, yazi)
		x0 += gw + (2 if olcek > 1 else 1)
	return img


# ---------------------------------------------------------------- şirket logosu (önbellekli)
## {"img": Image, "tex": ImageTexture, "kaynak": yol ya da "", "tur": "logo"|"rozet"}.
## klasor: şirketin proje klasörü (ayarlarda proje_klasoru varsa o kazanır).
static func sirket_logo(sirket: String, klasor: String, renk: Color) -> Dictionary:
	if _ayar_surum != AyarKaynak.surum:   # v9.6: arayüzden logo seçildi -> ayar ve bellek tazelenir
		_ayar_surum = AyarKaynak.surum
		bellek_temizle()
	ayar_yukle()
	var k := String(_klasorler.get(sirket, klasor))
	var anahtar := sirket + "|" + k
	if _mem.has(anahtar):
		return _mem[anahtar]
	var kaynak := String(_logolar.get(sirket, ""))
	var zorla_rozet := kaynak == "rozet"   # v9.6: kullanıcı "baş harf rozeti" seçti   # dil: yok
	var elle_kaynak := kaynak != "" and not zorla_rozet   # v9.6: kaynak kullanıcının seçtiği dosya (önbellekte işaretlenir)
	if zorla_rozet:
		kaynak = ""
	if kaynak == "" or not FileAccess.file_exists(kaynak):
		kaynak = ""
	var dizin := onbellek_yolu()
	var hash := str(absi(sirket.hash()))
	var png := dizin + "/" + hash + ".png"
	var meta_yol := dizin + "/" + hash + ".json"
	var meta = null
	if FileAccess.file_exists(meta_yol):
		meta = JSON.parse_string(FileAccess.get_file_as_string(meta_yol))
	var simdi := Time.get_unix_time_from_system()
	if kaynak == "":
		# kaynak daha önce bulunduysa ve tazeyse yeniden aranmaz
		if not zorla_rozet and meta is Dictionary and String(meta.get("kaynak", "")) != "" and FileAccess.file_exists(String(meta["kaynak"])) \
				and simdi - float(meta.get("arama", 0.0)) < ARAMA_OMRU and String(meta.get("klasor", "")) == k and int(meta.get("surum", 0)) == ARAMA_SURUM and not bool(meta.get("elle", false)):   # v9.6: elle seçilmiş dosya otomatiğe dönünce kullanılmaz
			kaynak = String(meta["kaynak"])
		elif k != "" and not zorla_rozet:
			kaynak = kaynak_bul(k)
	var sonuc: Dictionary
	if kaynak == "":
		var r := rozet(sirket, renk)
		sonuc = {"img": r, "tex": ImageTexture.create_from_image(r), "kaynak": "", "tur": "rozet"}
		if meta is Dictionary and FileAccess.file_exists(png):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(png) if png.begins_with("user://") else png)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(meta_yol) if meta_yol.begins_with("user://") else meta_yol)
	else:
		var mt := int(FileAccess.get_modified_time(kaynak))
		var img: Image = null
		if meta is Dictionary and String(meta.get("kaynak", "")) == kaynak and int(meta.get("mtime", -1)) == mt and FileAccess.file_exists(png):
			img = Image.load_from_file(png)
		if img == null or img.is_empty():
			var ham := goruntu_yukle(kaynak)
			if ham != null:
				img = sekizli(ham)
				DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dizin) if dizin.begins_with("user://") else dizin)
				img.save_png(png)
				var f := FileAccess.open(meta_yol, FileAccess.WRITE)
				if f != null:
					f.store_string(JSON.stringify({"kaynak": kaynak, "mtime": mt, "arama": simdi, "klasor": k, "surum": ARAMA_SURUM, "elle": elle_kaynak and kaynak == String(_logolar.get(sirket, ""))}))
					f.close()
		if img == null or img.is_empty():
			var r2 := rozet(sirket, renk)
			sonuc = {"img": r2, "tex": ImageTexture.create_from_image(r2), "kaynak": "", "tur": "rozet"}
		else:
			img.convert(Image.FORMAT_RGBA8)
			sonuc = {"img": img, "tex": ImageTexture.create_from_image(img), "kaynak": kaynak, "tur": "logo"}
	_mem[anahtar] = sonuc
	return sonuc


static func bellek_temizle() -> void:
	_mem.clear()
	_ayar_okundu = false


## v9.5: tek büyük yuvarlak "O" (daire halka; sıfır dar ve oval okunur, bu daire). Rozet görüntüsüne yazılır.
static func _halka_o(img: Image, renk: Color) -> void:
	var c := Vector2(BOYUT * 0.5 - 0.5, BOYUT * 0.5 - 0.5)
	for y in BOYUT:
		for x in BOYUT:
			var d := Vector2(x, y).distance_to(c)
			if d <= 10.6 and d >= 6.6:
				img.set_pixel(x, y, renk)
