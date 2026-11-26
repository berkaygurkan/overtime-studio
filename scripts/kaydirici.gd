class_name Kaydirici
extends RefCounted
## Ortak kaydırma (TASARIM_V5 §5, QA 2): sürüklenebilir çubuk (>=10 px geniş, tutamak >=32 px, boşluğa tıklayınca bir sayfa),
## içeriği sol tuşla tutup sürükleme (4 px eşik), tekerlek, ↑/↓/PgUp/PgDn/Home/End.
## Birim: "içerik birimi". Piksel içerik için px_birim=1; plazada birim = kat (yuvarla=true, px_birim = bir katın ekran yüksekliği).
## Koordinatlar uygulama (mantıksal 420x660) koordinatıdır.

const BAR_W := 10.0
const BAR_W_HV := 14.0
const TUT_MIN := 32.0
const ESIK := 4.0

var alan := Rect2()          ## içerik bölgesi (sürükleme/tıklama burada)
var bar := Rect2()           ## çubuk izi (BAR_W geniş)
var icerik := 0.0            ## toplam içerik (birim)
var gorunur := 0.0           ## görünen kısım (birim)
var adim := 36.0             ## ok tuşu / tekerlek adımı (birim)
var px_birim := 1.0
var yuvarla := false
var degisti := Callable()    ## ofs değişince çağrılır
var ofs := 0.0 : set = _ofs_ayarla
var hover := false

var _sur := ""               ## "" | "tutamak" | "icerik"
var _tut_ofs := 0.0
var _bas_y := 0.0
var _bas_ofs := 0.0
var _suruklendi := false

func maks() -> float:
	return maxf(0.0, icerik - gorunur)

func gerekli() -> bool:
	return maks() > 0.001

func _ofs_ayarla(v: float) -> void:
	var y := clampf(v, 0.0, maks())
	if yuvarla:
		y = roundf(y)
	if y != ofs:
		ofs = y
		if degisti.is_valid():
			degisti.call()
	else:
		ofs = y

## Düzen: bölge + çubuk izi + içerik. Konum korunur (sıkıştırılır).
func duzen(a: Rect2, bar_r: Rect2, icerik_u: float, gorunur_u: float) -> void:
	alan = a
	bar = bar_r
	icerik = icerik_u
	gorunur = gorunur_u
	ofs = ofs   # sıkıştır

func tutamak() -> Rect2:
	if not gerekli():
		return Rect2()
	var th := clampf(bar.size.y * gorunur / icerik, minf(TUT_MIN, bar.size.y), bar.size.y)
	var oran := ofs / maks()
	return Rect2(bar.position.x, bar.position.y + (bar.size.y - th) * oran, bar.size.x, th)

## Çubuğun tıklanabilir alanı (hover'da kalınlaşan, sola doğru geniş).
func bar_vurus() -> Rect2:
	return Rect2(bar.position.x - 6.0, bar.position.y, bar.size.x + 8.0, bar.size.y)

## Basış: 0 ilgisiz · 1 çubuk (tüketildi) · 2 içerik (sürükleme beklemede; tıklama bırakınca)
func bas(p: Vector2) -> int:
	if not gerekli():
		return 0
	if bar_vurus().has_point(p):
		var t := tutamak()
		if t.grow_individual(6, 0, 2, 0).has_point(p):
			_sur = "tutamak"
			_tut_ofs = p.y - t.position.y
		else:
			ofs = ofs + (-gorunur if p.y < t.position.y else gorunur)
		return 1
	if alan.has_point(p):
		_sur = "icerik"
		_bas_y = p.y
		_bas_ofs = ofs
		_suruklendi = false
		return 2
	return 0

## Hareket (sol tuş basılıyken). true: kaydırma sürüyor (tıklama iptal).
func hareket(p: Vector2) -> bool:
	if _sur == "tutamak":
		var t := tutamak()
		var serbest := bar.size.y - t.size.y
		if serbest > 0.0:
			ofs = (p.y - _tut_ofs - bar.position.y) / serbest * maks()
		return true
	if _sur == "icerik":
		if not _suruklendi and absf(p.y - _bas_y) < ESIK:
			return false
		_suruklendi = true
		ofs = _bas_ofs - (p.y - _bas_y) / px_birim
		return true
	return false

## Bırakma: içerik sürüklemesi olduysa true (tıklama sayılmaz).
func birak() -> bool:
	var s := _suruklendi or _sur == "tutamak"
	_sur = ""
	_suruklendi = false
	return s

func aktif() -> bool:
	return _sur != ""

func tekerlek(dir: int) -> void:
	ofs = ofs + dir * adim

func tus(k: int) -> bool:
	if not gerekli():
		return false
	match k:
		KEY_UP: ofs = ofs - adim
		KEY_DOWN: ofs = ofs + adim
		KEY_PAGEUP: ofs = ofs - maxf(gorunur - (1.0 if yuvarla else adim), 1.0)
		KEY_PAGEDOWN: ofs = ofs + maxf(gorunur - (1.0 if yuvarla else adim), 1.0)
		KEY_HOME: ofs = 0.0
		KEY_END: ofs = maks()
		_: return false
	return true

func hover_ayarla(p: Vector2) -> bool:
	var h := gerekli() and (bar_vurus().has_point(p) or _sur == "tutamak")
	if h != hover:
		hover = h
		return true
	return false

## Çizim. org: çizilen CanvasItem'ın uygulama koordinatındaki başlangıcı.
func ciz(c: CanvasItem, org: Vector2, iz: Color, tut: Color, tut_hv: Color) -> void:
	if not gerekli():
		return
	var r := Rect2(bar.position - org, bar.size)
	Yazi.kutu(c, r, iz, 5.0)
	var t := tutamak()
	var tr := Rect2(t.position - org, t.size)
	if hover or _sur == "tutamak":
		tr = Rect2(tr.position.x - (BAR_W_HV - BAR_W), tr.position.y, BAR_W_HV, tr.size.y)
	Yazi.kutu(c, tr, tut_hv if (hover or _sur == "tutamak") else tut, 5.0)
