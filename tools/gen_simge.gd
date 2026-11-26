extends SceneTree
## Overtime simgesi (BRANDING.md): koyu lacivert yuvarlak köşeli kare, 3 katlı bina, en üstte saat akrepli yanık sarı pencere, kırmızı anten ışığı.
## Çalıştır: godot --headless --path . --script res://tools/gen_simge.gd
## Çıktı: brand/simge_<n>.png (16 24 32 48 64 128 256), brand/overtime.ico (PNG gömülü, çok boyutlu), shots/v7_simge.png (yan yana önizleme).
## 16/24/32 px elle ızgara (dikdörtgen listeleri); 48 = 24x2, 64/128/256 = 32x(2/4/8) nearest.

const BG := Color("1E2440")
const PAL := {
	"B": Color("C9D1DE"),   # bina gövdesi
	"b": Color("8FA0B8"),   # gölge / silme
	"C": Color("7FD8E8"),   # cam
	"Y": Color("FFC94A"),   # yanık pencere
	"k": Color("1E2440"),   # saat akrebi
	"R": Color("FF5A5A"),   # anten ışığı
	"W": Color("2F3A66"),   # kapı
}
const KENAR := Color("3A4572")

# Her şekil: [x0, y0, x1, y1, harf] (kapsayıcı); sırayla boyanır.
const S32 := [
	[15, 2, 16, 3, "R"], [15, 4, 16, 8, "B"],
	[11, 9, 20, 9, "b"], [11, 10, 20, 14, "B"], [20, 10, 20, 14, "b"], [13, 10, 18, 13, "Y"],
	[15, 10, 15, 12, "k"], [15, 12, 17, 12, "k"],
	[9, 15, 22, 15, "b"], [9, 16, 22, 20, "B"], [22, 16, 22, 20, "b"],
	[11, 17, 12, 18, "C"], [15, 17, 16, 18, "C"], [19, 17, 20, 18, "C"],
	[7, 21, 24, 21, "b"], [7, 22, 24, 28, "B"], [24, 22, 24, 28, "b"],
	[9, 23, 10, 24, "C"], [13, 23, 14, 24, "C"], [17, 23, 18, 24, "C"], [21, 23, 22, 24, "C"],
	[14, 25, 17, 28, "W"], [5, 29, 26, 29, "b"],
]
const S24 := [
	[11, 1, 12, 2, "R"], [11, 3, 12, 6, "B"],
	[8, 7, 15, 7, "b"], [8, 8, 15, 11, "B"], [15, 8, 15, 11, "b"], [10, 8, 13, 10, "Y"],
	[11, 8, 11, 9, "k"], [11, 9, 12, 9, "k"],
	[6, 12, 17, 12, "b"], [6, 13, 17, 16, "B"], [17, 13, 17, 16, "b"],
	[8, 14, 9, 15, "C"], [11, 14, 12, 15, "C"], [14, 14, 15, 15, "C"],
	[4, 17, 19, 17, "b"], [4, 18, 19, 21, "B"], [19, 18, 19, 21, "b"],
	[6, 19, 7, 20, "C"], [16, 19, 17, 20, "C"], [11, 19, 12, 21, "W"],
	[3, 22, 20, 22, "b"],
]
const S16 := [
	[7, 1, 8, 1, "R"], [7, 2, 8, 3, "B"],
	[5, 4, 10, 6, "B"], [6, 4, 9, 5, "Y"], [7, 4, 7, 5, "k"], [8, 5, 8, 5, "k"],
	[4, 7, 11, 9, "B"], [5, 8, 5, 8, "C"], [7, 8, 8, 8, "C"], [10, 8, 10, 8, "C"],
	[3, 10, 12, 13, "B"], [4, 11, 4, 11, "C"], [11, 11, 11, 11, "C"], [7, 11, 8, 13, "W"],
	[2, 14, 13, 14, "b"],
]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://brand"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	var g16 := _ciz(16, S16, 3)
	var g24 := _ciz(24, S24, 4)
	var g32 := _ciz(32, S32, 6)
	var out := {
		16: g16, 24: g24, 32: g32,
		48: _buyut(g24, 48), 64: _buyut(g32, 64), 128: _buyut(g32, 128), 256: _buyut(g32, 256),
	}
	var boyutlar := [16, 24, 32, 48, 64, 128, 256]
	for n in boyutlar:
		(out[n] as Image).save_png("res://brand/simge_%d.png" % n)
	_ico_yaz(out, boyutlar, "res://brand/overtime.ico")
	_onizleme(out, boyutlar, "res://shots/v7_simge.png")
	print("SIMGE: ", boyutlar, " + overtime.ico + shots/v7_simge.png")
	quit(0)

func _ciz(n: int, sekiller: Array, r: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# yuvarlak köşeli kare (piksel köşe)
	for y in n:
		for x in n:
			var dx := maxi(maxi(r - x, x - (n - 1 - r)), 0)
			var dy := maxi(maxi(r - y, y - (n - 1 - r)), 0)
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(x, y, BG)
	# ince açık kenar (içe doğru 1 px, yalnız 24+)
	if n >= 24:
		for x in n:
			for y in [0, n - 1]:
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, KENAR)
		for y in n:
			for x in [0, n - 1]:
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, KENAR)
	for s in sekiller:
		var c: Color = PAL[String(s[4])]
		for y in range(int(s[1]), int(s[3]) + 1):
			for x in range(int(s[0]), int(s[2]) + 1):
				img.set_pixel(x, y, c)
	return img

func _buyut(kaynak: Image, n: int) -> Image:
	var img := kaynak.duplicate() as Image
	img.resize(n, n, Image.INTERPOLATE_NEAREST)
	return img

## PNG gömülü ICO: ICONDIR(6) + N x ICONDIRENTRY(16) + PNG verileri.
func _ico_yaz(imgs: Dictionary, boyutlar: Array, yol: String) -> void:
	var pngler: Array = []
	for n in boyutlar:
		pngler.append((imgs[n] as Image).save_png_to_buffer())
	var b := PackedByteArray()
	b.resize(6)
	b.encode_u16(0, 0)
	b.encode_u16(2, 1)
	b.encode_u16(4, boyutlar.size())
	var ofs := 6 + 16 * boyutlar.size()
	for i in boyutlar.size():
		var n: int = boyutlar[i]
		var e := PackedByteArray()
		e.resize(16)
		e[0] = 0 if n >= 256 else n
		e[1] = 0 if n >= 256 else n
		e[2] = 0
		e[3] = 0
		e.encode_u16(4, 1)
		e.encode_u16(6, 32)
		e.encode_u32(8, (pngler[i] as PackedByteArray).size())
		e.encode_u32(12, ofs)
		b.append_array(e)
		ofs += (pngler[i] as PackedByteArray).size()
	for p in pngler:
		b.append_array(p)
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()

## Bütün boyutlar yan yana (hepsi 128 px yüksekliğe nearest büyütülmüş, 16/24/32/48/64 net piksel görünsün).
func _onizleme(imgs: Dictionary, boyutlar: Array, yol: String) -> void:
	var sayfa := Image.create(1040, 200, false, Image.FORMAT_RGBA8)
	sayfa.fill(Color("2b2f45"))
	var x := 16
	for n in boyutlar:
		var hedef := 128
		var k := maxi(1, hedef / n)
		var b := (imgs[n] as Image).duplicate() as Image
		if n < 128:
			b.resize(n * k, n * k, Image.INTERPOLATE_NEAREST)
		else:
			b.resize(128, 128, Image.INTERPOLATE_NEAREST)
		sayfa.blend_rect(b, Rect2i(0, 0, b.get_width(), b.get_height()), Vector2i(x, 16))
		x += b.get_width() + 16
	sayfa.save_png(yol)
