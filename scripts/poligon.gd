class_name Poligon
extends RefCounted
## Pencere şekli: render edilmiş görüntünün alfa kanalından satır-satır dış çokgen (tıklama bölgesi = çizim bölgesi).

## adim: satır adımı (px), esik: alfa eşiği (0..1), kenar: dışa pay (px). Gerçek piksel koordinatı döner.
static func hull(img: Image, adim := 4, esik := 0.06, kenar := 2) -> PackedVector2Array:
	if img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var d := img.get_data()
	var thr := int(esik * 255.0)
	var sol := PackedVector2Array()
	var sag := PackedVector2Array()
	var son_y := 0
	for y in range(0, h, adim):
		var row := y * w * 4
		var l := -1
		for x in range(0, w, 2):
			if d[row + x * 4 + 3] > thr:
				l = x
				break
		if l < 0:
			continue
		var r := l
		for x in range(w - 1, l - 1, -2):
			if d[row + x * 4 + 3] > thr:
				r = x
				break
		sol.append(Vector2(maxf(l - kenar, 0.0), y))
		sag.append(Vector2(minf(r + kenar + 1, w), y))
		son_y = y
	if sol.is_empty():
		return PackedVector2Array()
	sol.append(Vector2(sol[sol.size() - 1].x, son_y + adim))
	sag.append(Vector2(sag[sag.size() - 1].x, son_y + adim))
	var out := PackedVector2Array()
	out.append_array(sol)
	sag.reverse()
	out.append_array(sag)
	return out

## Görüntü üstüne çokgeni ince çizgiyle çizer (test/doğrulama).
static func ciz(img: Image, poli: PackedVector2Array, renk := Color(1, 0, 0, 1)) -> void:
	for i in poli.size():
		var a := poli[i]
		var b := poli[(i + 1) % poli.size()]
		var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
		for k in n:
			var p := a.lerp(b, float(k) / float(n))
			var px := int(p.x)
			var py := int(p.y)
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, renk)
