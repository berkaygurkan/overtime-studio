extends SceneTree
## Uygulama v2 ekran görüntüleri + olay tabanlı gezinme testi (gizli, ekran dışı):
##   OFIS_ORNEK=1 Godot --path . --position -4000,-4000 --script res://tools/ekran_goruntusu_v2.gd   -> shots/v3_*.png
##   (OFIS_ORNEK yok = gerçek veri)                                                                  -> shots/v3g_*.png
var onek := "v3_"
var app: Control
var sonuc: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	await _bekle(0.25)
	var img := root.get_viewport().get_texture().get_image()
	var yol := ProjectSettings.globalize_path("res://shots/%s%s.png" % [onek, ad])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	img.save_png(yol)
	print("kaydedildi: ", yol, " ", img.get_size())

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _hareket(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p * 2.0   # pencere pikseli (taban x2)
	ev.global_position = p * 2.0
	Input.parse_input_event(ev)
	await _bekle(0.15)

func _tikla(p: Vector2, buton: int = MOUSE_BUTTON_LEFT) -> void:
	for basili in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = p * 2.0
		ev.global_position = p * 2.0
		ev.button_index = buton
		ev.pressed = basili
		Input.parse_input_event(ev)
		await _bekle(0.05)

func _initialize() -> void:
	if OS.get_environment("OFIS_ORNEK") != "1":
		onek = "v3g_"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await _bekle(1.0)
	await _kaydet("plaza")
	var plaza = app._plaza
	if plaza.kat_sayisi() == 0:
		print("kat yok (gerçek veri boş) - gezinme testi atlandı")
		quit()
		return
	# plaza hover (ilk kat)
	var hedef := 0
	var kr: Dictionary = plaza._katlar[hedef]
	var p: Vector2 = (kr["front"][0] + kr["front"][2]) * 0.5
	await _hareket(p)
	_kontrol("plaza hover kat", app._hover_kat == hedef)
	await _kaydet("plaza_hover")
	# gerçek olayla tıkla -> ofis
	await _tikla(p)
	await _bekle(0.7)
	_kontrol("plaza tikla -> ofis", app.gorunum == "ofis")
	await _kaydet("ofis")
	var ofis = app._ofis
	# kişi hover
	if ofis._kisiler.size() > 0:
		var k0: Dictionary = ofis._kisiler[0]
		var nd: Node3D = k0["node"]
		var kp: Vector2 = ofis.kamera.unproject_position(nd.global_position + Vector3(0, 0.5, 0))
		await _hareket(kp)
		_kontrol("ofis hover kisi", not app._hover_kisi.is_empty())
		await _kaydet("ofis_hover")
	# özet satırı hover (ada vurgusu) + tıkla -> detay
	if ofis._satirlar.size() > 0:
		var sr: Rect2 = ofis._satirlar[0]["r"]
		await _hareket(sr.get_center())
		_kontrol("serit hover ada vurgusu", ofis._hl_mid != "")
		await _kaydet("ofis_serit_hover")
		await _tikla(sr.get_center())
		await _bekle(0.7)
		_kontrol("serit tikla -> detay", app.gorunum == "detay")
		await _kaydet("detay")
		# tekerlek (olay) + sağ tık -> ofis
		var ev := InputEventMouseButton.new()
		ev.position = Vector2(180, 280)
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
		ev.pressed = true
		Input.parse_input_event(ev)
		await _bekle(0.1)
		print("detay kaydirma: ", app._detay.scroll, " / ", app._detay.max_scroll)
		await _tikla(Vector2(90, 140), MOUSE_BUTTON_RIGHT)
		await _bekle(0.7)
		_kontrol("sag tik geri -> ofis", app.gorunum == "ofis")
		# arşiv
		var ar: Rect2 = ofis._arsiv_r
		if ar.size.x > 0:
			await _tikla(ar.get_center())
			_kontrol("arsiv listesi acildi", ofis.arsiv_acik_mi())
			await _kaydet("ofis_arsiv")
			await _tikla(ar.get_center())
	await _tikla(Vector2(90, 140), MOUSE_BUTTON_RIGHT)
	await _bekle(0.7)
	_kontrol("sag tik geri -> plaza", app.gorunum == "plaza")
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size() - kotu, "/", sonuc.size(), " tamam")
	quit()
