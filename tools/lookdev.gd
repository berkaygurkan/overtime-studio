extends SceneTree
## Görünüm geliştirme çıktıları (gizli, ekran dışı pencere):
##   Godot --path . --position -4000,-4000 --script res://tools/lookdev.gd
## OFIS_SHOTS=plaza,gece,ofis,kadro (varsayılan hepsi). Çıktı: shots/v2_*.png

func _kare(n: int) -> void:
	for i in n:
		await process_frame

func _kaydet_img(img: Image, ad: String) -> void:
	var yol := ProjectSettings.globalize_path("res://shots/%s.png" % ad)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	img.save_png(yol)
	print("kaydedildi: ", yol, " ", img.get_size())

func _kaydet(ad: String) -> void:
	await _kare(6)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _model() -> Dictionary:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())

func _initialize() -> void:
	var which := OS.get_environment("OFIS_SHOTS")
	if which == "":
		which = "plaza,gece,ofis,kadro"
	var m := _model()
	if "plaza" in which or "gece" in which:
		var s = load("res://scenes/plaza.tscn").instantiate()
		s.animasyon = false
		s.saat = 14.0
		root.add_child(s)
		await _kare(2)
		s.kur(m)
		s.ilerle(3)
		if "plaza" in which:
			await _kaydet("v2_plaza")
		if "gece" in which:
			s.saat_ayarla(21.0)
			s.ilerle(3)
			await _kaydet("v2_plaza_gece")
		s.queue_free()
		await _kare(2)
	if "ofis" in which:
		var o = load("res://scenes/ofis.tscn").instantiate()
		o.animasyon = false
		root.add_child(o)
		await _kare(2)
		o.kur(m["floors"][0])
		o.ilerle(3)
		await _kaydet("v2_ofis")
		var zi: Image = o.sv.get_texture().get_image()
		zi.resize(zi.get_width() * 4, zi.get_height() * 4, Image.INTERPOLATE_NEAREST)
		_kaydet_img(zi, "v2_ofis_x4")
		o.queue_free()
		await _kare(2)
	for nn in [1, 2]:
		if ("ofis%d" % nn) in which:
			var on = load("res://scenes/ofis.tscn").instantiate()
			on.animasyon = false
			root.add_child(on)
			await _kare(2)
			var fn: Dictionary = m["floors"][0].duplicate(true)
			fn["managers"] = fn["managers"].slice(0, nn)
			on.kur(fn)
			on.ilerle(3)
			await _kare(6)
			var zn: Image = on.sv.get_texture().get_image()
			zn.resize(zn.get_width() * 4, zn.get_height() * 4, Image.INTERPOLATE_NEAREST)
			_kaydet_img(zn, "v2_ofis%d_x4" % nn)
			on.queue_free()
			await _kare(2)
	if "ofis3" in which:
		var o3 = load("res://scenes/ofis.tscn").instantiate()
		o3.animasyon = false
		root.add_child(o3)
		await _kare(2)
		var f3: Dictionary = m["floors"][0].duplicate(true)
		f3["managers"].append(m["floors"][1]["managers"][0])
		o3.kur(f3)
		o3.ilerle(3)
		await _kare(6)
		var z3: Image = o3.sv.get_texture().get_image()
		z3.resize(z3.get_width() * 4, z3.get_height() * 4, Image.INTERPOLATE_NEAREST)
		_kaydet_img(z3, "v2_ofis3_x4")
		o3.queue_free()
		await _kare(2)
	if "kadro" in which:
		await _kadro()
	quit()

func _kadro() -> void:
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.size = Vector2i(300, 190)
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfe5ee")
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	var zemin := Modeller.p(sv, "b", Vector3(14, 0.2, 7), Vector3(0, -0.1, 0.5), Color("eef1f5"), {"tile": 1.0})
	var roller := ["mudur", "kidemli", "uygulayici", "asset-ustasi", "test-kosucu", "tarayici", "serbest"]
	var modeller := ["opus", "opus", "sonnet", "sonnet", "sonnet", "haiku", "fable"]
	for i in roller.size():
		var k := Modeller.kisi(roller[i], 11 + i * 7, "ayakta", modeller[i])
		k.position = Vector3((i - 3) * 1.05, 0, 1.4)
		k.rotation_degrees.y = 8
		sv.add_child(k)
	var otur := ["mudur", "uygulayici", "asset-ustasi", "test-kosucu", "tarayici", "serbest"]
	var pozlar := ["otur_yaz", "otur_yaz", "uyukla", "otur_yaz", "yaslan", "otur_yaz"]
	for i in otur.size():
		var g := Node3D.new()
		g.position = Vector3((i - 2.5) * 1.35, 0, -1.2)
		g.rotation_degrees.y = 180.0 if i % 2 == 1 else 0.0
		var masa := Modeller.masa_takimi(otur[i])
		g.add_child(masa)
		Modeller.ekran_ayarla(masa, true, i)
		var k := Modeller.kisi(otur[i], 40 + i * 5, pozlar[i], "sonnet")
		k.position = Vector3(0, 0, -0.36)
		g.add_child(k)
		sv.add_child(g)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.4
	var bas := Basis.from_euler(Vector3(-deg_to_rad(20), deg_to_rad(14), 0))
	cam.transform = Transform3D(bas, Vector3(0, 0.8, 0.3) + bas.z * 40)
	sv.add_child(cam)
	await _kare(8)
	var img := sv.get_texture().get_image()
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	_kaydet_img(img, "v2_kadro")
	sv.queue_free()
