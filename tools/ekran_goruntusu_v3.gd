extends SceneTree
## Ofis v3 ekran görüntüleri + olay tabanlı tıklama yolu testi. Pencere ekran dışında (OFIS_TEST=1), gizli başlatılır:
##   $env:OFIS_TEST=1; $env:OFIS_ORNEK=1; Start-Process -WindowStyle Hidden -Wait Godot_console.exe --path . --script res://tools/ekran_goruntusu_v3.gd
##   Örnek veri -> shots/v4_*.png ; gerçek veri (OFIS_ORNEK yok) -> shots/v4g_*.png
## Her görüntü: düz (alfa korunur), _dama (dama tahtası zemin üstünde), poligon (_cokgen: kırmızı ince çizgi).
var onek := "v4_"
var app: Control
var sonuc: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 6) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s.png" % [onek, ad])

func _kaydet(ad: String, poli := false) -> void:
	await _bekle(0.35)
	await _kare(4)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_yol(ad))
	var dama := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var k := ((x / 12) + (y / 12)) % 2
			dama.set_pixel(x, y, Color("b9bcc4") if k == 0 else Color("e4e6ea"))
	dama.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	dama.save_png(_yol(ad + "_dama"))
	if poli:
		var pl := Poligon.hull(img, 4, 0.06)
		var kopya := dama.duplicate()
		Poligon.ciz(kopya, pl, Color(1, 0, 0, 1))
		kopya.save_png(_yol("cokgen" if ad == "plaza_gunduz" else "cokgen_" + ad))
		print("poligon ", ad, ": ", pl.size(), " nokta")
	print("kaydedildi: ", ad, " ", img.get_size())

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _hareket(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	Input.parse_input_event(ev)
	await _bekle(0.15)

func _tikla(p: Vector2, buton: int = MOUSE_BUTTON_LEFT) -> void:
	var ev0 := InputEventMouseMotion.new()
	ev0.position = p
	ev0.global_position = p
	Input.parse_input_event(ev0)
	await _bekle(0.05)
	for basili in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = p
		ev.global_position = p
		ev.button_index = buton
		ev.pressed = basili
		Input.parse_input_event(ev)
		await _bekle(0.05)

func _tus(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	await _bekle(0.05)

func _initialize() -> void:
	if OS.get_environment("OFIS_ORNEK") != "1":
		onek = "v4g_"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	print("PENCERE KONUMU: ", DisplayServer.window_get_position(), " boyut ", DisplayServer.window_get_size(), " test=", app.test)
	await _kaydet("plaza_gunduz", true)
	var plaza = app._plaza
	# gece
	app.saat_degistir(23.0)
	await _bekle(0.5)
	await _kaydet("plaza_gece")
	app.saat_degistir(13.5)
	await _bekle(0.5)
	if plaza.kat_sayisi() == 0:
		print("kat yok (gerçek veri boş): gezinme atlandı")
		app.lejant_ac()
		await _kaydet("lejant")
		app.lejant_kapat()
		await _tikla(Vector2(200, 300), MOUSE_BUTTON_RIGHT)
		await _kaydet("menu")
		quit()
		return
	# 1) plaza kişi → hover → detay
	var kisi := {}
	var kat_i := 0
	for i in plaza._katlar.size():
		var kk: Array = plaza._katlar[i]["kisiler"]
		if kk.size() > 0:
			kisi = kk[0]
			kat_i = i
			break
	if not kisi.is_empty():
		var r: Rect2 = kisi["rect"]
		var p := r.get_center()
		await _hareket(p)
		_kontrol("plaza hover kisi", String(app._hedef.get("tip", "")) == "kisi")
		await _kaydet("plaza_hover_kisi")
		await _tikla(p)
		await _bekle(0.6)
		_kontrol("plaza kisi tikla -> detay", app.gorunum == "detay")
		await _kaydet("detay_plazadan")
		await _tus(KEY_ESCAPE)
		await _bekle(0.6)
		_kontrol("Esc -> plaza", app.gorunum == "plaza")
	# 2) kat boşluğuna tık → ofis
	var kr: Dictionary = plaza._katlar[kat_i]
	var fp: PackedVector2Array = kr["front"]
	var bos := fp[0].lerp(fp[2], 0.5)
	var bulundu := false
	for ox in [0.08, 0.92, 0.5, 0.2, 0.8]:
		var q := fp[0].lerp(fp[1], ox).lerp(fp[3].lerp(fp[2], ox), 0.55)
		var h: Dictionary = plaza.hedef_at(q)
		if String(h.get("tip", "")) == "kat":
			bos = q
			bulundu = true
			break
	await _hareket(bos)
	_kontrol("plaza hover kat (bos alan)", bulundu and String(app._hedef.get("tip", "")) == "kat")
	await _kaydet("plaza_hover_kat")
	await _tikla(bos)
	await _bekle(0.7)
	_kontrol("kat tikla -> ofis", app.gorunum == "ofis")
	await _bekle(0.4)
	await _kaydet("ofis", true)
	var ofis = app._ofis
	# ofis hover kişi
	if ofis._kisiler.size() > 0:
		var e: Dictionary = ofis._kisiler[0]
		await _hareket((e["rect"] as Rect2).get_center())
		_kontrol("ofis hover kisi", String(app._hedef.get("tip", "")) == "kisi")
		await _kaydet("ofis_hover")
	# şerit → detay
	if ofis._satirlar.size() > 0:
		var sr: Rect2 = ofis._satirlar[0]["r"]
		await _hareket(sr.get_center())
		_kontrol("serit hover", String(app._hedef.get("tip", "")) == "kart")
		await _kaydet("ofis_serit_hover")
		await _tikla(sr.get_center())
		await _bekle(0.7)
		_kontrol("serit tikla -> detay", app.gorunum == "detay")
		await _kaydet("detay", true)
		# tekerlek
		var ev := InputEventMouseButton.new()
		ev.position = Vector2(200, 400)
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
		ev.pressed = true
		Input.parse_input_event(ev)
		await _bekle(0.1)
		print("detay kaydirma: ", app._detay.scroll, " / ", app._detay.max_scroll)
		await _kaydet("detay_kaydirilmis")
		# sağ tık menüsü → Geri
		await _tikla(Vector2(300, 300), MOUSE_BUTTON_RIGHT)
		_kontrol("sag tik menu acildi", app._menu_acik)
		await _kaydet("menu", true)
		var geri_r := Rect2()
		for o in app._menu_ogeler:
			if String(o["eylem"]) == "geri":
				geri_r = o["rect"]
		if geri_r.size.x > 0:
			await _tikla(geri_r.get_center())
			await _bekle(0.7)
		_kontrol("menu Geri -> ofis", app.gorunum == "ofis")
		# arşiv
		var ar: Rect2 = ofis._arsiv_r
		if ar.size.x > 0:
			await _tikla(ar.get_center())
			_kontrol("arsiv acildi", ofis.arsiv_acik_mi())
			await _kaydet("ofis_arsiv")
			app.veri_ver(app._veri.duplicate(true))
			_kontrol("arsiv veri yenilenince acik kalir", ofis.arsiv_acik_mi())
			await _tikla(ar.get_center())
			_kontrol("arsiv kapandi", not ofis.arsiv_acik_mi())
	await _tus(KEY_ESCAPE)
	await _bekle(0.7)
	_kontrol("Esc -> plaza (ofisten)", app.gorunum == "plaza")
	# lejant
	app.lejant_ac()
	await _kaydet("lejant", true)
	await _tus(KEY_ESCAPE)
	_kontrol("Esc lejanti kapatir", not app._lejant_acik)
	# --- ek senaryolar (arşiv, kaydırma, boş durum, ölçek, sürükleme, ayar)
	await _ekler()
	# menü plazada
	await _tikla(Vector2(120, 520), MOUSE_BUTTON_RIGHT)
	await _kaydet("menu_plaza")
	await _tus(KEY_ESCAPE)
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size() - kotu, "/", sonuc.size(), " tamam")
	quit()

func _sentetik() -> Dictionary:
	var d: Dictionary = app._veri.duplicate(true)
	var ek: Array = []
	var adlar := ["Çok Uzun Şirket Adı Burada Bitiyor", "atlas", "Merkez", "Kuzey Rüzgârı"]
	var src: Array = d["floors"]
	for i in adlar.size():
		var kopya: Dictionary = (src[i % src.size()] as Dictionary).duplicate(true)
		kopya["key"] = "sent-%d" % i
		kopya["name"] = adlar[i]
		for m in kopya["managers"]:
			m["id"] = "%s-%d" % [m["id"], i]
			for w in m["workers"]:
				w["id"] = "%s-%d" % [w["id"], i]
		ek.append(kopya)
	(d["floors"] as Array).append_array(ek)
	return d

func _ekler() -> void:
	var orijinal: Dictionary = app._veri.duplicate(true)
	# arşivli kat: ofis → Arşiv aç → veri yenile (açık kalmalı) → kapat
	var ark := ""
	for f in orijinal["floors"]:
		for m in f["managers"]:
			if m["state"] == "away":
				ark = String(f["key"])
	if ark != "":
		app.kat_ac(ark)
		await _bekle(0.8)
		var ar: Rect2 = app._ofis._arsiv_r
		_kontrol("arsiv dugmesi var", ar.size.x > 0)
		await _tikla(ar.get_center())
		_kontrol("arsiv acildi", app._ofis.arsiv_acik_mi())
		await _kaydet("ofis_arsiv")
		app.veri_ver(app._veri.duplicate(true))
		_kontrol("arsiv veri yenilenince acik kalir", app._ofis.arsiv_acik_mi())
		await _tikla(app._ofis._arsiv_r.get_center())
		_kontrol("arsiv kapandi", not app._ofis.arsiv_acik_mi())
		await _tus(KEY_ESCAPE)
		await _bekle(0.7)
	# 3 adalı ofis (kişiler küçülmüyor)
	var d3: Dictionary = orijinal.duplicate(true)
	var f3: Dictionary = d3["floors"][0]
	var ms: Array = f3["managers"]
	while ms.size() < 3:
		var c: Dictionary = (ms[0] as Dictionary).duplicate(true)
		c["id"] = "ek%d" % ms.size()
		c["state"] = "working"
		c["title"] = "Üçüncü oturum: ek iş"
		for w in c["workers"]:
			w["id"] = "%s-ek%d" % [w["id"], ms.size()]
		ms.append(c)
	app.veri_kaynagi = func() -> Dictionary: return d3
	app._tara()
	await _bekle(0.5)
	app.kat_ac(String(f3["key"]))
	await _bekle(0.8)
	await _kaydet("ofis_3ada", true)
	await _tus(KEY_ESCAPE)
	await _bekle(0.6)
	app.veri_kaynagi = func() -> Dictionary: return orijinal
	app._tara()
	await _bekle(0.5)
	# kaydırma: 9 katlı sentetik plaza
	if app.gorunum == "plaza":
		var syn := _sentetik()
		app.veri_kaynagi = func() -> Dictionary: return syn
		app._tara()
		await _bekle(0.6)
		await _kaydet("plaza_kaydirma")
		var ok: Rect2 = app._plaza._ok_ust
		_kontrol("ust ok gostergesi var", ok.size.x > 0)
		await _tikla(ok.get_center())
		await _bekle(0.6)
		_kontrol("ok tikla -> kat kaydi", app._plaza._off == 1)
		var ev := InputEventMouseButton.new()
		ev.position = Vector2(200, 300)
		ev.button_index = MOUSE_BUTTON_WHEEL_UP
		ev.pressed = true
		Input.parse_input_event(ev)
		await _bekle(0.5)
		_kontrol("tekerlek yukari -> ust katlar", app._plaza._off == 2)
		await _kaydet("plaza_kaydirma2")
	# boş durum + hata
	var bos := {"now": 1795600000.0, "floors": [], "error": "klasör yok: C:/Users/pc/.claude/projects"}
	app.veri_kaynagi = func() -> Dictionary: return bos
	app._tara()
	app._plaza.hata_metni = "klasör yok: C:/Users/pc/.claude/projects"
	await _bekle(0.5)
	await _kaydet("plaza_bos")
	app.veri_kaynagi = func() -> Dictionary: return orijinal
	app._tara()
	await _bekle(0.6)
	# ölçek 1.5x
	app.olcek_ayarla(1.5)
	await _bekle(0.8)
	print("OLCEK 1.5 pencere: ", DisplayServer.window_get_size(), " viewport: ", root.get_viewport().get_visible_rect().size)
	await _kaydet("olcek15")
	app.olcek_ayarla(1.0)
	await _bekle(0.6)
	# sürükleme eşiği + taşıma (sentetik ekran koordinatı)
	var bas: Vector2i = DisplayServer.window_get_position()
	app._bas_basili = true
	app._bas_nokta = Vector2(10, 10)
	app._bas_ekran = Vector2i(100, 100)
	app._bas_pencere = bas
	app._suruklendi = false
	app._surukle_hareket(Vector2i(102, 101), Vector2(12, 11))
	_kontrol("surukleme: 4 px esik altinda tasimaz", DisplayServer.window_get_position() == bas)
	app._surukle_hareket(Vector2i(130, 120), Vector2(40, 30))
	_kontrol("surukleme: esik ustunde tasir", DisplayServer.window_get_position() == bas + Vector2i(30, 20))
	app._bas_birak()
	get_root().position = bas
	# ayar dosyası
	app.hep_ustte = true
	app.lejant_goruldu = true
	app._ayar_kaydet()
	var f := FileAccess.open("user://ofis_ayarlar_test.json", FileAccess.READ)
	var js = JSON.parse_string(f.get_as_text())
	print("AYAR DOSYASI: ", js)
	_kontrol("ayar kaydi (x,y,olcek,ust,lejant)", js is Dictionary and js.has("x") and js.has("olcek") and js.get("ust") == true and js.get("lejant") == true)
	app.hep_ustte = false
	app._ayar_kaydet()
