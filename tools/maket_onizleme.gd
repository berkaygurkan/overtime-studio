extends SceneTree
## v9.2 maket önizlemesi (gizli masaüstü): tools/calistir_v3.ps1 -Ornek 1 -Betik res://tools/maket_onizleme.gd
## Çıktı (shots/): v92_maketler.png (ızgara, normal) · v92_maketler_haldir.png (haldir, parlama) · v92_maketler_gercek.png (oyun ölçeği ×2)
##   v92_maket_<tema>.png (tema başına büyük) . Konsol: düğüm sayısı, IK erişim hatası, ayak izi ihlali.
const MK = preload("res://scripts/maketler.gd")
const PITCH := 27.0
const YAW := 20.0
const NS := {"bilardo": 7, "pelus": 4, "tezgah": 5, "takvim": 6, "plaza": 10, "disli": 3, "atari": 2, "monitor": 3, "telefon": 2, "tahta": 6}

var sv: SubViewport
var kok: Node3D
var kam: Camera3D

func _kare(n: int) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s.png" % ad)

func _say(nd: Node) -> int:
	var c := 1
	for ch in nd.get_children():
		c += _say(ch)
	return c

func _temizle() -> void:
	for ch in kok.get_children():
		kok.remove_child(ch)
		ch.free()

func _kur_sahne(tema: String, n: int, seviye: String, kisi_say: int) -> Node3D:
	var idx: int = MK.temalar().find(tema)
	Modeller.p(kok, "b", Vector3(9, 0.04, 8), Vector3(0, -0.02, 0), Color("e6dccb"), {"tile": 0.9})
	var mk: Node3D = MK.kur(tema, Modeller.SIRKET_PALET[idx % 8])
	kok.add_child(mk)
	var pts: Array = MK.noktalar(tema)
	for i in mini(kisi_say, pts.size()):
		var pt: Dictionary = pts[i]
		var rol: String = pt["rol"] if pt["rol"] != "*" else "kidemli"
		var k := Modeller.kisi(rol, 100 + i * 17 + idx, "ayakta", "sonnet")
		kok.add_child(k)
		k.position = pt["pos"]
		k.rotation.y = pt["yaw"]
		MK.etkilesim(mk, k, rol, n)
	MK.sus(mk, n, seviye)
	return mk

func _render(tema: String, n: int, seviye: String, ppu: float, w: int, h: int, kisi_say: int) -> Image:
	sv.size = Vector2i(w, h)
	kam.size = float(h) / ppu
	var bas := Basis.from_euler(Vector3(-deg_to_rad(PITCH), deg_to_rad(YAW), 0.0))
	var merkez := Vector3(0.0, 0.5, 0.2)
	kam.transform = Transform3D(bas, merkez + bas.z * 60.0)
	_temizle()
	var mk := _kur_sahne(tema, n, seviye, kisi_say)
	print("DUGUM ", tema, " ", _say(mk), " (maket)  ", mk.get_child_count(), " cocuk")
	await _kare(4)
	var img: Image = sv.get_texture().get_image()
	_temizle()
	return img

func _ik_rapor(tema: String) -> void:
	_temizle()
	var idx: int = MK.temalar().find(tema)
	var mk: Node3D = MK.kur(tema, Modeller.SIRKET_PALET[idx % 8])
	kok.add_child(mk)
	var b: Vector2 = MK.boyut(tema)
	var pts: Array = MK.noktalar(tema)
	var satir := "IK " + tema + ":"
	for pt in pts:
		var rol: String = pt["rol"] if pt["rol"] != "*" else "kidemli"
		var k := Modeller.kisi(rol, 5, "ayakta", "sonnet")
		kok.add_child(k)
		k.position = pt["pos"]
		k.rotation.y = pt["yaw"]
		var mx := 0.0
		for n in 24:
			MK.etkilesim(mk, k, rol, n)
			mx = maxf(mx, float(k.get_meta("ik_kalan", 0.0)))
		var p: Vector3 = pt["pos"]
		var icerde := absf(p.x) < b.x / 2.0 + 0.12 and absf(p.z) < b.y / 2.0 + 0.12
		satir += "  [%s %.2f%s]" % [pt["rol"], mx, " ICERDE!" if icerde else ""]
	print(satir)
	_temizle()

func _izgara(resimler: Array, hucre: Vector2i, kol: int, ad: String, etiketler: Array, olcek: int = 1) -> void:
	var satir := int(ceil(float(resimler.size()) / float(kol)))
	var cv := SubViewport.new()
	cv.size = Vector2i(hucre.x * kol, hucre.y * satir)
	cv.transparent_bg = false
	cv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(cv)
	for i in resimler.size():
		var im: Image = resimler[i]
		if olcek > 1:
			im.resize(im.get_width() * olcek, im.get_height() * olcek, Image.INTERPOLATE_NEAREST)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(im)
		tr.position = Vector2((i % kol) * hucre.x, (i / kol) * hucre.y)
		tr.size = Vector2(hucre)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		cv.add_child(tr)
		var lb := Label.new()
		lb.text = etiketler[i]
		lb.position = tr.position + Vector2(8, 4)
		lb.add_theme_font_size_override("font_size", 22)
		lb.add_theme_color_override("font_color", Color.WHITE)
		lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 6)
		cv.add_child(lb)
	await _kare(4)
	var out: Image = cv.get_texture().get_image()
	out.save_png(_yol(ad))
	print("kaydedildi: ", _yol(ad), " ", out.get_size())
	cv.queue_free()

func _initialize() -> void:
	await _ana()
	quit()

func _ana() -> void:
	RenderingServer.set_default_clear_color(Color("cfd8e6"))
	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = false
	sv.msaa_3d = Viewport.MSAA_2X
	sv.size = Vector2i(560, 480)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	kok = Node3D.new()
	sv.add_child(kok)
	kam = Camera3D.new()
	kam.projection = Camera3D.PROJECTION_ORTHOGONAL
	kam.far = 300.0
	sv.add_child(kam)
	await _kare(2)
	var temalar: Array = MK.temalar()
	for t in temalar:
		_ik_rapor(t)
	# ızgaralar
	var a := []
	var h := []
	var g := []
	for t in temalar:
		a.append(await _render(t, NS[t], "normal", 170.0, 560, 480, 1))
		h.append(await _render(t, NS[t] + 9, "haldir", 170.0, 560, 480, 1))
		g.append(await _render(t, NS[t], "normal", 40.0, 240, 200, 2))
	await _izgara(a, Vector2i(560, 480), 5, "v92_maketler", temalar)
	await _izgara(h, Vector2i(560, 480), 5, "v92_maketler_haldir", temalar)
	await _izgara(g, Vector2i(480, 400), 5, "v92_maketler_gercek", temalar, 2)
	# tema başına büyük
	for t in temalar:
		var im: Image = await _render(t, NS[t], "normal", 300.0, 900, 800, 2)
		im.save_png(_yol("v92_maket_" + t))
		var im0: Image = await _render(t, NS[t], "normal", 300.0, 900, 800, 0)
		im0.save_png(_yol("v92_maket_" + t + "_bos"))
	print("BITTI")
