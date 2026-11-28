extends SceneTree
## QA v2 okunurluk ölçümü: WCAG kontrast (yazı rengi / arka plan) + gerçek piksel yazı yüksekliği.
##   Godot --path . --position -4000,-4000 --script res://tools/qa_olcum.gd
## Çıktı stdout. Uygulama kodunu değiştirmez.
var app: Control
var NOW := 1795600000.0
const MIN_ORAN := 4.5

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

static func lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

static func oran(a: Color, b: Color) -> float:
	var la := lum(a)
	var lb := lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

static func over(fg: Color, bg: Color) -> Color:
	return Color(fg.r * fg.a + bg.r * (1.0 - fg.a), fg.g * fg.a + bg.g * (1.0 - fg.a), fg.b * fg.a + bg.b * (1.0 - fg.a), 1.0)

# --- piksel örnekleme: dikdörtgen (gerçek piksel) için en sık renk = arka plan
func bg_mod(img: Image, r: Rect2i) -> Color:
	var h := {}
	for y in range(maxi(r.position.y, 0), mini(r.end.y, img.get_height())):
		for x in range(maxi(r.position.x, 0), mini(r.end.x, img.get_width())):
			var c := img.get_pixel(x, y)
			var k := Color8(int(c.r8 / 6) * 6, int(c.g8 / 6) * 6, int(c.b8 / 6) * 6).to_html(false)
			h[k] = h.get(k, 0) + 1
	var best := ""
	var bn := -1
	for k in h:
		if h[k] > bn:
			bn = h[k]
			best = k
	return Color(best) if best != "" else Color.MAGENTA

## Dikdörtgendeki piksellerin yazı rengine en uzak olmayanlarını "yazı", mod rengi "arka plan" sayar; en kötü arka plan (yazıya en yakın parlaklık) da raporlanır.
func olc(img: Image, ad: String, r_ic: Rect2, yazi: Color, em_ic: float) -> void:
	var r := Rect2i(int(r_ic.position.x * 2), int(r_ic.position.y * 2), int(r_ic.size.x * 2), int(r_ic.size.y * 2))
	var bg := bg_mod(img, r)
	# yazı rengini gerçek pikselden de bul: arka plana en uzak piksel
	var uz := 0.0
	var ex := yazi
	for y in range(maxi(r.position.y, 0), mini(r.end.y, img.get_height())):
		for x in range(maxi(r.position.x, 0), mini(r.end.x, img.get_width())):
			var c := img.get_pixel(x, y)
			var d: float = abs(lum(c) - lum(bg))
			if d > uz:
				uz = d
				ex = c
	var o_kod := oran(yazi, bg)
	var o_pik := oran(ex, bg)
	print("%-44s bg=%s yazi(kod)=%s oran=%.2f | pikselde en zıt=%s oran=%.2f | em=%.0f gp %s" % [ad, bg.to_html(false), yazi.to_html(false), o_kod, ex.to_html(false), o_pik, em_ic * 2.0, "GEÇMEZ" if minf(o_kod, o_pik) < MIN_ORAN else "ok"])

func yerel(img: Image, ad: String, r_ic: Rect2, yazi: Color) -> void:
	var r := Rect2i(int(r_ic.position.x * 2) - 4, int(r_ic.position.y * 2) - 4, int(r_ic.size.x * 2) + 8, int(r_ic.size.y * 2) + 8)
	var n := 0
	var kot3 := 0
	var kot45 := 0
	var toplam_o := 0.0
	var ymin := 99999
	var ymax := -1
	for y in range(maxi(r.position.y, 1), mini(r.end.y, img.get_height() - 1)):
		for x in range(maxi(r.position.x, 1), mini(r.end.x, img.get_width() - 1)):
			var c := img.get_pixel(x, y)
			if abs(c.r - yazi.r) + abs(c.g - yazi.g) + abs(c.b - yazi.b) > 0.06:
				continue
			# komşular (4 piksel uzak: 2x ölçek, yazı kalınlığı >=2 px)
			var sum := 0.0
			var cnt := 0
			for d in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3), Vector2i(-3, -3), Vector2i(3, 3), Vector2i(-3, 3), Vector2i(3, -3)]:
				var q := img.get_pixel(clampi(x + d.x, 0, img.get_width() - 1), clampi(y + d.y, 0, img.get_height() - 1))
				if abs(q.r - yazi.r) + abs(q.g - yazi.g) + abs(q.b - yazi.b) > 0.06:
					sum += oran(yazi, q)
					cnt += 1
			if cnt == 0:
				continue
			var o := sum / float(cnt)
			n += 1
			toplam_o += o
			ymin = mini(ymin, y)
			ymax = maxi(ymax, y)
			if o < 3.0:
				kot3 += 1
			if o < 4.5:
				kot45 += 1
	if n == 0:
		print("%-44s (yazı pikseli bulunamadı)" % ad)
		return
	print("%-44s YEREL: yazı piksel=%d  ort.oran=%.2f  <3.0: %%%d  <4.5: %%%d  yazı yüksekliği(bbox)=%d gp" % [ad, n, toplam_o / n, 100 * kot3 / n, 100 * kot45 / n, ymax - ymin + 1])

func cap_olc(size: int) -> void:
	pass

func _initialize() -> void:
	# --- 1. yazı tipi gerçek yükseklik kalibrasyonu (2B, canvas_items 2x)
	var cal := Control.new()
	cal.size = Vector2(180, 270)
	cal.draw.connect(func():
		cal.draw_rect(Rect2(0, 0, 180, 270), Color.BLACK)
		var f := ThemeDB.fallback_font
		var y := 20.0
		for s in [6, 7, 8]:
			cal.draw_string(f, Vector2(10, y + 10), "HEFÇ", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color.WHITE)
			cal.draw_string(f, Vector2(80, y + 10), "xaeo", HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color.WHITE)
			y += 20.0)
	root.add_child(cal)
	await _bekle(0.5)
	var img := root.get_viewport().get_texture().get_image()
	print("--- GLYPH YÜKSEKLİĞİ (gerçek px; ekran=%s) ---" % img.get_size())
	var y0 := 20.0
	for s in [6, 7, 8]:
		for kol in [[10.0, "H (büyük harf)"], [80.0, "x (küçük harf x-height)"]]:
			var ymin := 9999
			var ymax := -1
			for y in range(int(y0 * 2), int((y0 + 14) * 2)):
				for x in range(int(kol[0] * 2), int((kol[0] + 8) * 2)):
					if img.get_pixel(x, y).r > 0.5:
						ymin = mini(ymin, y)
						ymax = maxi(ymax, y)
			print("font boyutu %d (iç px) -> em %d gp ; %s yüksekliği = %d gerçek px" % [s, s * 2, kol[1], ymax - ymin + 1])
		y0 += 20.0
	cal.queue_free()
	# palet
	print("--- PALET ---")
	for l in ["w", "e", "y", "o", "b", "g", "G", "B", "E", "k", "U"]:
		print(l, " ", Sprites.renk(l).to_html(false))

	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var model = JSON.parse_string(f.get_as_text())
	app.veri_kaynagi = func() -> Dictionary: return model
	root.add_child(app)
	await _bekle(1.0)

	# --- 2. Plaza Label3D'leri (örnek veri, gündüz)
	print("--- PLAZA LABEL3D (örnek veri, 14:00) ---")
	await _label3d_olc("plaza örnek")
	# 6 kat
	var fl: Array = []
	var adlar := ["Fluff Frenzy", "MarketSuite", "Uğrak", "Merkez", "atlas", "Çok Uzun Şirket Adı Burada"]
	for i in 6:
		fl.append({"key": "k%d" % i, "name": adlar[i], "path": "", "last_active": NOW, "lit": i % 2 == 0,
			"managers": [{"id": "m%d" % i, "title": "t", "state": "working" if i % 2 == 0 else "idle", "last_active": NOW, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "", "workers": []}]})
	app.veri_ver({"now": NOW, "floors": fl})
	await _bekle(0.6)
	print("--- PLAZA LABEL3D (6 kat) ---")
	await _label3d_olc("plaza 6 kat")
	app._plaza.saat_ayarla(23.0)
	await _bekle(0.4)
	print("--- PLAZA LABEL3D (6 kat, gece 23:00) ---")
	await _label3d_olc("plaza 6 kat gece")
	app._plaza.saat_ayarla(14.0)

	# --- 3. 2B metinler: örnek veriyle her ekran
	app.veri_ver(model)
	await _bekle(0.5)
	var im := root.get_viewport().get_texture().get_image()
	print("--- ÜST ÇUBUK (plaza) ---")
	olc(im, "üst çubuk 'OFİS PLAZA'", Rect2(5, 2, 50, 8), Color.WHITE, 7)
	# plaza hover alt bilgi
	var k0: Dictionary = app._plaza._katlar[0]
	var ev := InputEventMouseMotion.new()
	var pp: Vector2 = (k0["front"][0] + k0["front"][2]) * 0.5
	ev.position = pp * 2.0
	ev.global_position = pp * 2.0
	Input.parse_input_event(ev)
	await _bekle(0.3)
	im = root.get_viewport().get_texture().get_image()
	olc(im, "plaza hover alt bilgi şeridi", Rect2(5, 259, 170, 9), Color("ffe9a8"), 7)
	app.kat_ac(String(model["floors"][0]["key"]))
	await _bekle(0.8)
	var ev2 := InputEventMouseMotion.new()
	ev2.position = Vector2(-50, -50)
	Input.parse_input_event(ev2)
	await _bekle(0.3)
	im = root.get_viewport().get_texture().get_image()
	print("--- OFİS: üst çubuk ve özet şeridi ---")
	olc(im, "üst çubuk '‹ Geri'", Rect2(5, 2, 28, 8), Color("9fb4ff"), 7)
	olc(im, "üst çubuk başlık", Rect2(40, 2, 60, 8), Color.WHITE, 7)
	olc(im, "şerit başlık (şirket adı)", Rect2(5, 177, 60, 10), Color.WHITE, 8)
	olc(im, "satır1 başlık", Rect2(18, 188, 85, 9), Color("f2f4fa"), 7)
	olc(im, "satır1 ilerleme '1/4'", Rect2(145, 188, 18, 9), Color("c8d0e4"), 7)
	olc(im, "satır1 işçi sayısı", Rect2(170, 188, 8, 9), Color("c8d0e4"), 7)
	olc(im, "satır1 alt satır (adım/özet)", Rect2(18, 197, 150, 8), Color("8f9ab8"), 6)
	olc(im, "satır2 başlık", Rect2(18, 214, 85, 9), Color("f2f4fa"), 7)
	olc(im, "satır2 alt satır", Rect2(18, 223, 150, 8), Color("8f9ab8"), 6)
	# hover kartı (işçi)
	var kk: Dictionary = app._ofis._kisiler[0]
	var kp: Vector2 = app._ofis.kamera.unproject_position((kk["node"] as Node3D).global_position + Vector3(0, 0.5, 0))
	var ev3 := InputEventMouseMotion.new()
	ev3.position = kp * 2.0
	ev3.global_position = kp * 2.0
	Input.parse_input_event(ev3)
	await _bekle(0.3)
	im = root.get_viewport().get_texture().get_image()
	print("--- HOVER KARTI konum ", kp, " ---")
	if not app._hover_kisi.is_empty():
		var pos: Vector2 = app._mouse + Vector2(8, 8)
		pos.x = clampf(pos.x, 2.0, 180 - 124.0 - 2.0)
		if pos.y + 70.0 > 173.0:
			pos.y = app._mouse.y - 70.0 - 8.0
		olc(im, "kart ünvan (altın)", Rect2(pos.x + 4, pos.y + 3, 70, 8), Color("ffd24a"), 7)
		olc(im, "kart açıklama (f2f4fa)", Rect2(pos.x + 4, pos.y + 11, 110, 7), Color("f2f4fa"), 6)
		olc(im, "kart son araç (9fa8c4)", Rect2(pos.x + 4, pos.y + 34, 115, 7), Color("9fa8c4"), 6)
	# --- 4. Detay: analitik + piksel
	app.detay_ac("m1")
	await _bekle(0.8)
	im = root.get_viewport().get_texture().get_image()
	print("--- DETAY (örnek m1) ---")
	var D := load("res://scripts/detay.gd")
	var panel := Sprites.renk("U")
	var PAN := Color("2a2140")
	var zemin := over(Color(0.03, 0.03, 0.07, 0.86), Color.WHITE)
	print("detay zemin en kötü (alttaki sahne beyaz): ", zemin.to_html(false), "  tipik(sahne ~ #889): ", over(Color(0.03, 0.03, 0.07, 0.86), Color("889abb")).to_html(false))
	var zm := over(Color(0.03, 0.03, 0.07, 0.86), Color("7090b0"))
	var liste := [
		["başlık 'w' 8", "w", 8, zm], ["durum çipi 'Çalışıyor' (w üstü G)", "w", 7, Sprites.renk("G")],
		["'son hareket' (e) 6", "e", 6, zm], ["adım (y) 7", "y", 7, zm], ["PLAN başlığı (o) 6", "o", 6, zm],
		["plan: bekleyen (w) 7", "w", 7, zm], ["plan: biten (e) 7", "e", 7, zm], ["SON ÖZET (o) 6", "o", 6, zm], ["özet metni (b) 7", "b", 7, zm],
		["kart ünvan (w) 7 / PANEL", "w", 7, PAN], ["kart açıklama (e) 6 / PANEL", "e", 6, PAN], ["kart satırı (y) 6 / PANEL", "y", 6, PAN],
		["kart 'Çalışıyor' (g) 6 / PANEL", "g", 6, PAN], ["kart 'Uyukluyor' (b) 6 / PANEL", "b", 6, PAN], ["kart 'Bitti' (e) 6 / PANEL", "e", 6, PAN],
	]
	for l in liste:
		var c: Color = Sprites.renk(l[1])
		var o := oran(c, l[3])
		print("%-44s yazı=%s zemin=%s oran=%.2f em=%d gp %s" % [l[0], c.to_html(false), (l[3] as Color).to_html(false), o, int(l[2]) * 2, "GEÇMEZ" if o < MIN_ORAN else "ok"])
	var wc := Color("f6edd9")
	print("'SENİ BEKLİYOR' çipi: k üstü y: ", "%.2f" % oran(Sprites.renk("k"), Sprites.renk("y")))
	print("'İşçileri izliyor' çipi: w üstü B: ", "%.2f" % oran(wc, Sprites.renk("B")), "  'Boşta' w üstü E: ", "%.2f" % oran(wc, Sprites.renk("E")), "  'Eve gitti' w üstü k(1b1426): ", "%.2f" % oran(wc, Sprites.renk("k")))
	print("--- Çip durum renkleri üstü 'w' ---")
	for s in ["working", "delegating", "waiting", "idle", "away"]:
		var bgc: Color = D.durum_renk(s)
		var tc: Color = Sprites.renk("k") if s == "waiting" else Sprites.renk("w")
		print("%-12s etiket='%s' oran=%.2f" % [s, D.durum_etiketi(s), oran(tc, bgc)])
	print("--- Şerit durum noktaları (kontrast bg 252d45) ---")
	for s in ["working", "delegating", "waiting", "idle", "away"]:
		var c2: Color = load("res://scripts/sahne_ofis.gd").DURUM_RENK[s]
		print("%-12s nokta=%s oran(252d45)=%.2f" % [s, c2.to_html(false), oran(c2, Color("252d45"))])
	# kart hover metinleri (kodla)
	var kart := Color(0.06, 0.07, 0.13, 0.96)
	var kb := over(kart, Color("7090b0"))
	for t in [["kart satır f2f4fa", "f2f4fa"], ["kart son araç 9fa8c4", "9fa8c4"], ["kart ünvan ffd24a", "ffd24a"]]:
		print("%-24s oran=%.2f" % [t[0], oran(Color(t[1]), kb)])
	for st in ["working", "done", "stale"]:
		var cc: Color = D.isci_renk(st).lightened(0.25)
		print("kart durum satırı işçi %s: %s oran=%.2f" % [st, cc.to_html(false), oran(cc, kb)])
	for st in ["working", "delegating", "waiting", "idle"]:
		var cc2: Color = D.durum_renk(st).lightened(0.3)
		print("kart durum satırı müdür %s: %s oran=%.2f" % [st, cc2.to_html(false), oran(cc2, kb)])
	# piksel doğrulama: detay ekranından birkaç bölge
	print("--- DETAY piksel örnekleri ---")
	olc(im, "detay başlık", Rect2(5, 14, 110, 9), Sprites.renk("w"), 8)
	olc(im, "detay özet", Rect2(5, 120, 170, 9), Sprites.renk("b"), 7)
	var kot := 0
	print("BİTTİ")
	quit()

func _label3d_olc(ad: String) -> void:
	var pl = app._plaza
	var im := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots/qa2"))
	im.save_png(ProjectSettings.globalize_path("res://shots/qa2/olcum_%s.png" % ad.replace(" ", "_")))
	var labels: Array = []
	_topla(pl.kok, labels)
	for l in labels:
		var lb: Label3D = l
		var sp: Vector2 = pl.kamera.unproject_position(lb.global_position)
		var f: Font = lb.font
		var gen := f.get_string_size(lb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lb.font_size).x * lb.pixel_size
		var ppu := 1.0 / lb.pixel_size
		var w_ic := gen * ppu
		var h_ic := float(lb.font_size)
		olc(im, "%s: '%s' px=%d" % [ad, lb.text, lb.font_size], Rect2(sp.x - w_ic / 2.0, sp.y - h_ic * 0.55, w_ic, h_ic * 0.9), lb.modulate, h_ic)
		yerel(im, "   -> yerel", Rect2(sp.x - w_ic / 2.0, sp.y - h_ic * 0.55, w_ic, h_ic * 0.9), lb.modulate)

func _topla(n: Node, out: Array) -> void:
	if n is Label3D:
		out.append(n)
	for c in n.get_children():
		_topla(c, out)
