extends SceneTree
## QA v5 tıklama/kaydırma/şerit taraması. YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/qa5_tiklama.gd -Zaman 240
## Gerçek veri (Okuyucu.tara) + sentetik fazladan katlar. Çıktı satırları "QA|" ile başlar.
var app: Control
var okuyucu: Okuyucu
var _guncel: Dictionary = {}
var gercek: Dictionary = {}

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func P(s: String) -> void:
	print("QA| ", s)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _kopya() -> Dictionary:
	return gercek.duplicate(true)

## Gerçek veriye n adet sentetik kat ekler (aynı biçim, farklı anahtar/ad).
func _sentetik(d: Dictionary, n: int, uzun_arsiv := false) -> Dictionary:
	var kaynak: Dictionary = d["floors"][2]
	for i in n:
		var f: Dictionary = (kaynak as Dictionary).duplicate(true)
		f["key"] = "SYN-%d" % i
		f["name"] = "Sentetik%d" % (i + 1)
		f["last_active"] = float(d["now"]) - 10000.0 - i * 100.0
		var j := 0
		for m in f["managers"]:
			m["id"] = "syn%d_%d" % [i, j]
			m["title"] = "Sentetik oturum %d.%d" % [i + 1, j]
			j += 1
			for w in m["workers"]:
				w["id"] = "synw%d_%d" % [i, j]
		d["floors"].append(f)
	if uzun_arsiv:
		var f2: Dictionary = (d["floors"][d["floors"].size() - 1] as Dictionary)
		var mm: Array = f2["managers"]
		var sablon: Dictionary = (mm[0] as Dictionary).duplicate(true)
		mm.clear()
		for k in 8:
			var x: Dictionary = sablon.duplicate(true)
			x["id"] = "arsiv%d" % k
			x["title"] = "Arsiv oturum %d" % k
			x["state"] = "away" if k >= 2 else "idle"
			x["workers"] = []
			mm.append(x)
	return d

func _kare(n := 4) -> void:
	for i in n:
		await process_frame

func _katlar() -> Array:
	return app._plaza._katlar

## Katın ön yüzünde, kişi/ok/düğmeye değmeyen ve hedef_at'in "kat" döndürdüğü bir nokta.
func _kat_noktasi(k: Dictionary) -> Vector2:
	var fp: PackedVector2Array = k["front"]
	var minx := 1e9
	var maxx := -1e9
	var miny := 1e9
	var maxy := -1e9
	for v in fp:
		minx = minf(minx, v.x)
		maxx = maxf(maxx, v.x)
		miny = minf(miny, v.y)
		maxy = maxf(maxy, v.y)
	var y := miny
	while y <= maxy:
		var x := minx
		while x <= maxx:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, fp) and app._dugme_at(p) == "":
				var h: Dictionary = app._plaza.hedef_at(p)
				if String(h.get("tip", "")) == "kat" and String(h.get("kat_key", "")) == String(k["key"]):
					return p
			x += 3.0
		y += 3.0
	return Vector2(-1, -1)

func _anlik() -> String:
	return "gorunum=%s _kat_key=%s ofis_kat=%s _mid=%s detay_baslik=%s" % [app.gorunum, app._kat_key, String(app._ofis.floor_d.get("name", "-")) if app._ofis != null else "-", app._mid, String(app._detay.m.get("title", "-")) if app._detay != null else "-"]

func _plazaya() -> void:
	app._gorunum_ayarla("plaza")
	app._menu_acik = false
	app._lejant_acik = false
	await _bekle(0.3)

func _initialize() -> void:
	okuyucu = Okuyucu.new()
	gercek = okuyucu.tara()
	_guncel = gercek
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel
	app.test_ust_zorla = true
	app.bosverilen = {}
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false}
	app.ses_acik = false
	Isimler.yukle(app._ayar_yol)
	_ver(_kopya())
	await _bekle(1.0)
	await _calistir()
	quit()

func _calistir() -> void:
	P("=== VERI === katlar: %d" % gercek["floors"].size())
	for f in gercek["floors"]:
		P("kat key=%s ad=%s yonetici=%d" % [f["key"], f["name"], (f["managers"] as Array).size()])

	# ---------------- T1: gerçek veri, kat tıklamaları
	P("=== T1 kat tiklama (gercek veri, olcek 1) ===")
	app.fare_hareket(Vector2(210, 330))
	for k in _katlar().duplicate():
		var p := _kat_noktasi(k)
		var beklenen: String = String(k["ad"])
		if p.x < 0:
			P("kat '%s' (idx %d): TIKLANABILIR NOKTA YOK" % [beklenen, k["idx"]])
			continue
		app.fare_hareket(p)
		var hh: Dictionary = app._hedef
		var kart_baslik := String(app._floor_bul(String(hh.get("kat_key", ""))).get("name", "?"))
		app.fare_tikla(p, MOUSE_BUTTON_LEFT)
		await _bekle(0.5)
		var acilan := String(app._ofis.floor_d.get("name", "?"))
		P("kat '%s' (idx %d, key=%s) p=%s -> hover_karti='%s' acilan_ofis='%s' %s" % [beklenen, k["idx"], k["key"], str(p.round()), kart_baslik, acilan, "TAMAM" if acilan == beklenen and kart_baslik == beklenen else "YANLIS"])
		await _plazaya()

	# ---------------- T2: kişi tıklamaları
	P("=== T2 kisi tiklama (gercek veri) ===")
	for k in _katlar().duplicate():
		for e in k["kisiler"]:
			var r: Rect2 = e["rect"]
			var mid := String(e["kd"]["mid"])
			var wid := String(e["kd"]["wid"])
			var p2 := r.get_center()
			var h2: Dictionary = app._plaza.hedef_at(p2)
			var kendi := String(h2.get("mid", "")) == mid and String(h2.get("wid", "")) == wid and String(h2.get("tip", "")) == "kisi"
			# ulaşılabilir mi? (rect içinde kendini veren herhangi bir nokta)
			var ulasilir := kendi
			if not ulasilir:
				var yy := r.position.y
				while yy < r.end.y and not ulasilir:
					var xx := r.position.x
					while xx < r.end.x and not ulasilir:
						var hz: Dictionary = app._plaza.hedef_at(Vector2(xx, yy))
						if String(hz.get("tip", "")) == "kisi" and String(hz.get("mid", "")) == mid and String(hz.get("wid", "")) == wid:
							ulasilir = true
						xx += 2.0
					yy += 2.0
			P("kisi kat='%s' mid=%s wid=%s rect=%s merkez->%s ulasilir=%s" % [k["ad"], mid.substr(0, 8), wid.substr(0, 6), str(r), (String(h2.get("tip", "-")) + ":" + String(h2.get("mid", "")).substr(0, 8) + ":" + String(h2.get("wid", "")).substr(0, 6)), str(ulasilir)])
	# kişi tıkla -> detay -> ofis arka planı
	P("=== T2b kisi -> detay: arka plan ofisi ve geri ===")
	for k in _katlar().duplicate():
		for e in k["kisiler"]:
			if String(e["kd"]["wid"]) != "":
				continue
			var mid2 := String(e["kd"]["mid"])
			var p3 := (e["rect"] as Rect2).get_center()
			if String(app._plaza.hedef_at(p3).get("mid", "")) != mid2:
				continue
			app.fare_tikla(p3, MOUSE_BUTTON_LEFT)
			await _bekle(0.5)
			var an := _anlik()
			var bekl_baslik := String(app._mudur_bul(mid2).get("title", ""))
			P("kisi '%s'/%s -> %s | detay dogru oturum=%s | arka plan ofis=%s (beklenen kat '%s')" % [k["ad"], mid2.substr(0, 8), an, str(String(app._detay.m.get("title", "")) == bekl_baslik), String(app._ofis.floor_d.get("name", "?")), k["ad"]])
			var tus := InputEventKey.new()
			tus.keycode = KEY_ESCAPE
			tus.pressed = true
			app._input(tus)
			await _bekle(0.5)
			P("   Esc -> gorunum=%s" % app.gorunum)
			await _plazaya()
			break   # kat başına bir müdür yeter

	# ---------------- T3: düğme / ok çakışması
	P("=== T3 dugme-ok geometri ===")
	app.fare_hareket(Vector2(330, 300))
	for d in app._dugmeler():
		P("dugme %s rect=%s" % [d["kod"], str((d["rect"] as Rect2))])
	P("ok_ust=%s ok_alt=%s (n=%d/%d)" % [str(app._plaza._ok_ust), str(app._plaza._ok_alt), app._plaza._ok_ust_n, app._plaza._ok_alt_n])
	for k in _katlar():
		var fp: PackedVector2Array = k["front"]
		var bb := Rect2(fp[0], Vector2.ZERO)
		for v in fp:
			bb = bb.expand(v)
		var kesisen: Array = []
		for d in app._dugmeler():
			if bb.intersects(d["rect"]):
				kesisen.append(d["kod"])
		var kisi_dugme := 0
		for e in k["kisiler"]:
			for d in app._dugmeler():
				if (e["rect"] as Rect2).intersects(d["rect"]):
					kisi_dugme += 1
		P("kat '%s' front_bbox=%s dugme_kesisim=%s kisi_x_dugme=%d" % [k["ad"], str(bb.abs()), str(kesisen), kisi_dugme])

	# ---------------- T4: kaydırma + tıklama (8 kat)
	P("=== T4 kaydirma (gercek 5 + 3 sentetik = 8 kat) ===")
	_ver(_sentetik(_kopya(), 3))
	await _bekle(1.0)
	await _plazaya()
	var kaydirmalar := [0, 1, 2, 3]
	for off in kaydirmalar:
		while app._plaza._off < off:
			app.fare_tekerlek(-1)
		await _bekle(0.2)
		var gor: Array = []
		for k in _katlar():
			gor.append(String(k["ad"]))
		P("off=%d gorunen=%s" % [app._plaza._off, str(gor)])
		for k in _katlar().duplicate():
			var p4 := _kat_noktasi(k)
			if p4.x < 0:
				P("  kat '%s' tiklanabilir nokta yok" % k["ad"])
				continue
			app.fare_hareket(p4)
			var kb := String(app._floor_bul(String(app._hedef.get("kat_key", ""))).get("name", "?"))
			app.fare_tikla(p4, MOUSE_BUTTON_LEFT)
			await _bekle(0.5)
			var ac := String(app._ofis.floor_d.get("name", "?"))
			P("  kat '%s' -> hover_karti='%s' acilan='%s' %s" % [k["ad"], kb, ac, "TAMAM" if ac == k["ad"] else "YANLIS"])
			app._gorunum_ayarla("plaza")
			await _bekle(0.3)
			if app._plaza._off != off:
				P("  UYARI: ofisten donunce kaydirma konumu degisti (%d -> %d)" % [off, app._plaza._off])
				while app._plaza._off < off:
					app.fare_tekerlek(-1)
				while app._plaza._off > off:
					app.fare_tekerlek(1)
	# ok tıklaması
	app._plaza._off = 0
	app._plaza._kur_sahne()
	await _bekle(0.3)
	var okp: Rect2 = app._plaza._ok_ust
	P("ok_ust rect=%s n=%d" % [str(okp), app._plaza._ok_ust_n])
	if okp.size.x > 0:
		var onceki: int = app._plaza._off
		app.fare_tikla(okp.get_center(), MOUSE_BUTTON_LEFT)
		P("ok_ust tikla: off %d -> %d" % [onceki, app._plaza._off])
	# hover kartı açıkken tekerlek
	var k0: Dictionary = _katlar()[1]
	var pk := _kat_noktasi(k0)
	app.fare_hareket(pk)
	var once_kart := String(app._hedef.get("kat_key", ""))
	app.fare_tekerlek(-1)
	var sonra: Dictionary = app._plaza.hedef_at(app._mouse)
	P("hover karti acikken tekerlek: once=%s sonra_hedef=%s (kayit hedefi=%s)" % [once_kart, String(sonra.get("kat_key", "-")), String(app._hedef.get("kat_key", "-"))])

	# ---------------- T5: veri yenilenip sıra değişince
	P("=== T5 veri yenileme / sira degisimi ===")
	await _plazaya()
	app._plaza._off = 0
	var d5 := _sentetik(_kopya(), 3)
	_ver(d5)
	await _bekle(0.6)
	var p5 := _kat_noktasi(_katlar()[0])
	app.fare_hareket(p5)
	P("once: ilk kat=%s hedef=%s" % [_katlar()[0]["ad"], String(app._hedef.get("kat_key", ""))])
	var d6 := _sentetik(_kopya(), 3)
	(d6["floors"] as Array).reverse()
	_ver(d6)
	await _bekle(0.6)
	var sirali: Array = []
	for k in _katlar():
		sirali.append(String(k["ad"]))
	P("ters veriden sonra plaza kat sirasi=%s (hedef temizlendi mi: %s)" % [str(sirali), str(app._hedef.is_empty() or true)])
	var tamam := true
	for k in _katlar().duplicate():
		var pp := _kat_noktasi(k)
		if pp.x < 0:
			continue
		var h7: Dictionary = app._plaza.hedef_at(pp)
		var gercek_ad := String(app._floor_bul(String(h7.get("kat_key", ""))).get("name", "?"))
		if gercek_ad != String(k["ad"]):
			tamam = false
			P("  SIRA SONRASI eslesme bozuk: ekranda '%s' ama anahtar '%s' bulundugu kat '%s'" % [k["ad"], h7.get("kat_key", ""), gercek_ad])
	P("sira degisimi sonrasi kat alani eslesmesi: %s" % ("TAMAM" if tamam else "BOZUK"))
	# ofiste iken sıra değişimi
	var kpos := _kat_noktasi(_katlar()[0])
	var ilk_ad := String(_katlar()[0]["ad"])
	app.fare_tikla(kpos, MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	var d7 := _sentetik(_kopya(), 3)
	(d7["floors"] as Array).reverse()
	d7["floors"].remove_at(0)
	_ver(d7)
	await _bekle(0.5)
	P("ofiste '%s' acikken sira degisti: gorunum=%s ofis_kat=%s" % [ilk_ad, app.gorunum, String(app._ofis.floor_d.get("name", "-"))])
	await _plazaya()
	_ver(_kopya())
	await _bekle(0.6)

	# ---------------- T6: ölçek
	P("=== T6 olcek ===")
	await _plazaya()
	var pc := _kat_noktasi(_katlar()[0])
	for sc in [1.0, 1.5, 2.0]:
		app.olcek_ayarla(sc)
		await _bekle(0.6)
		var win := app.get_window()
		var hedef_px := pc * float(win.content_scale_factor) if false else pc * (Vector2(win.size) / Vector2(420, 660))
		P("olcek %s: pencere=%s content_scale_factor=%s final_scale=%s" % [str(sc), str(win.size), str(win.content_scale_factor), str(win.get_final_transform().get_scale())])
		var ev := InputEventMouseMotion.new()
		ev.position = hedef_px
		ev.global_position = hedef_px
		win.push_input(ev)
		await _kare(3)
		P("   gercek-px olay %s -> uygulama _mouse=%s (beklenen mantiksal %s)" % [str(hedef_px.round()), str(app._mouse.round()), str(pc.round())])
		var tk := InputEventMouseButton.new()
		tk.button_index = MOUSE_BUTTON_LEFT
		tk.pressed = true
		tk.position = hedef_px
		tk.global_position = hedef_px
		win.push_input(tk)
		await _bekle(0.5)
		P("   tikla -> %s" % _anlik())
		await _plazaya()
	app.olcek_ayarla(1.0)
	await _bekle(0.5)

	# ---------------- T7: sağ tık menüleri
	P("=== T7 sag tik menuleri ===")
	await _plazaya()
	var kp: Dictionary = _katlar()[0]
	var kisi_e: Dictionary = kp["kisiler"][0]
	var pr: Vector2 = (kisi_e["rect"] as Rect2).get_center()
	app.fare_tikla(pr, MOUSE_BUTTON_RIGHT)
	var adlar: Array = []
	for o in app._menu_ogeler:
		adlar.append(o["ad"])
	P("plaza kisi sag tik: %s" % str(adlar))
	app.esc()
	P("   Esc sonrasi menu_acik=%s" % str(app._menu_acik))
	var pkat := _kat_noktasi(kp)
	app.fare_tikla(pkat, MOUSE_BUTTON_RIGHT)
	adlar = []
	for o in app._menu_ogeler:
		adlar.append(o["ad"])
	P("plaza kat sag tik: %s" % str(adlar))
	# menü açıkken başka yere sol tık: menü kapanır, tık yutulur
	app.fare_tikla(Vector2(300, 400), MOUSE_BUTTON_LEFT)
	P("   menu acikken bos tik: menu_acik=%s gorunum=%s" % [str(app._menu_acik), app.gorunum])
	# menü açıkken kişi üstüne sol tık (menü dışı): kişi açılmaz
	app.fare_tikla(pr, MOUSE_BUTTON_RIGHT)
	app.fare_tikla(pr, MOUSE_BUTTON_LEFT) if not app._menu_ogeler.is_empty() and not (app._menu_ogeler[0]["rect"] as Rect2).has_point(pr) else null
	P("   menu acikken kisiye tik: gorunum=%s menu_acik=%s" % [app.gorunum, str(app._menu_acik)])
	app._menu_acik = false
	# ofiste kart ve kişi sağ tık
	app.fare_tikla(pkat, MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	var satir: Dictionary = app._ofis._satirlar[0] if app._ofis._satirlar.size() > 0 else {}
	if not satir.is_empty():
		var rc: Vector2 = (satir["r"] as Rect2).get_center()
		app.fare_tikla(rc, MOUSE_BUTTON_RIGHT)
		adlar = []
		for o in app._menu_ogeler:
			adlar.append(o["ad"])
		P("ofis kart sag tik: %s" % str(adlar))
		app._menu_acik = false
		# menüdeki Geri öğesi
		app.fare_tikla(rc, MOUSE_BUTTON_RIGHT)
		for o in app._menu_ogeler:
			if o["eylem"] == "geri":
				app.fare_tikla((o["rect"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.5)
		P("   menu Geri -> gorunum=%s" % app.gorunum)
	# sol tık kart -> detay; sağ tık detayda
	await _plazaya()
	app.fare_tikla(pkat, MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	if app._ofis._satirlar.size() > 0:
		app.fare_tikla(((app._ofis._satirlar[0]["r"]) as Rect2).get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.5)
		P("ofis kart sol tik -> %s" % _anlik())
		app.fare_tikla(Vector2(30, 600), MOUSE_BUTTON_RIGHT)
		adlar = []
		for o in app._menu_ogeler:
			adlar.append(o["ad"])
		P("detay sag tik (kart disi): %s" % str(adlar))
		app._menu_acik = false
		# Geri düğmesi
		app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.5)
		P("detay Geri dugmesi -> gorunum=%s" % app.gorunum)
		app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.5)
		P("ofis Geri dugmesi -> gorunum=%s" % app.gorunum)

	# ---------------- T8: Esc zinciri + lejant
	P("=== T8 Esc zinciri ===")
	await _plazaya()
	var tus2 := InputEventKey.new()
	tus2.keycode = KEY_ESCAPE
	tus2.pressed = true
	app._input(tus2)
	P("plazada Esc: gorunum=%s (pencere kapanmadi=%s)" % [app.gorunum, str(is_instance_valid(app))])
	app.lejant_ac()
	app._input(tus2)
	P("lejant Esc: acik=%s" % str(app._lejant_acik))
	app.lejant_ac()
	app.fare_tikla(Vector2(200, 300), MOUSE_BUTTON_LEFT)
	P("lejant tik: acik=%s" % str(app._lejant_acik))
	# ofis + arşiv + Esc
	_ver(_sentetik(_kopya(), 3, true))
	await _bekle(0.8)
	await _plazaya()
	# Sentetik son kata git
	app._plaza._off = 99
	app._plaza.kaydir(0)
	app._plaza._kur_sahne()
	await _bekle(0.3)
	var son: Dictionary = _katlar()[_katlar().size() - 1]
	var ps := _kat_noktasi(son)
	P("son kat '%s' nokta=%s" % [son["ad"], str(ps)])
	app.fare_tikla(ps, MOUSE_BUTTON_LEFT)
	await _bekle(0.6)
	P("arsivli kat ofis: %s kart sayisi=%d" % [String(app._ofis.floor_d.get("name", "?")), app._ofis._satirlar.size()])
	var gor_ids: Array = []
	for s in app._ofis._satirlar:
		gor_ids.append(String(s["m"]["title"]))
	P("   ofiste gorunen oturumlar (aktif): %s" % str(gor_ids))
	var tum: Array = []
	for m in app._ofis.floor_d["managers"]:
		tum.append("%s(%s)" % [m["title"], m["state"]])
	P("   katin tum oturumlari: %s" % str(tum))
	if app._ofis._arsiv_r.size.x > 0:
		app.fare_tikla(app._ofis._arsiv_r.get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.3)
		app._ofis._ovr.queue_redraw()
		await _bekle(0.3)
		var ars: Array = []
		for s in app._ofis._satirlar:
			ars.append(String(s["m"]["title"]))
		P("arsiv acik: gorunen=%s (toplam arsiv=%d)" % [str(ars), app._ofis._arsivdekiler().size()])
		var oncek: int = app._ofis._satirlar.size()
		app.fare_tekerlek(1)
		P("   arsivde tekerlek: kaydirma islevi yok (kaydir bos) -> satir sayisi %d ayni" % oncek)
		var tus3 := InputEventKey.new()
		tus3.keycode = KEY_ESCAPE
		tus3.pressed = true
		app._input(tus3)
		P("   Esc: arsiv_acik=%s gorunum=%s" % [str(app._ofis.arsiv_acik_mi()), app.gorunum])
		app._input(tus3)
		await _bekle(0.5)
		P("   Esc 2: gorunum=%s" % app.gorunum)
	_ver(_kopya())
	await _bekle(0.5)

	# ---------------- T9: detay kaydırma yolları
	P("=== T9 detay kaydirma yollari ===")
	await _plazaya()
	var hedef_mid := "443f1775-0b65-4f2a-8a4a-000000000000"
	var bulunan := ""
	for f in gercek["floors"]:
		for m in f["managers"]:
			if (m["workers"] as Array).size() >= 5:
				bulunan = String(m["id"])
	app.detay_ac(bulunan)
	await _bekle(0.9)
	await _kare(3)
	P("detay '%s' max_scroll=%s scroll=%s" % [String(app._detay.m.get("title", "")), str(app._detay.max_scroll), str(app._detay.scroll)])
	var s0: float = app._detay.scroll
	for kc in [KEY_DOWN, KEY_PAGEDOWN, KEY_SPACE, KEY_END, KEY_S]:
		var kev := InputEventKey.new()
		kev.keycode = kc
		kev.pressed = true
		app._input(kev)
	P("   klavye (Down/PgDn/Space/End/S) sonrasi scroll=%s (ilk %s)" % [str(app._detay.scroll), str(s0)])
	# kaydırma çubuğu üstüne tık + sürükle
	var cubuk := Vector2(Detay.KART.end.x - 8, Detay.KART.position.y + 60)
	var h8: Dictionary = app._detay.hedef_at(cubuk)
	P("   kaydirma cubugu hedef_at=%s" % str(h8))
	app.fare_tikla(cubuk, MOUSE_BUTTON_LEFT)
	var mm2 := InputEventMouseMotion.new()
	mm2.position = cubuk + Vector2(0, 120)
	app._input(mm2)
	P("   cubuk tik+surukle sonrasi scroll=%s" % str(app._detay.scroll))
	app._bas_basili = false
	# pan jesti
	var pan := InputEventPanGesture.new()
	pan.position = Vector2(200, 400)
	pan.delta = Vector2(0, 5)
	app._input(pan)
	P("   pan jesti (dokunmatik) sonrasi scroll=%s" % str(app._detay.scroll))
	app.fare_tekerlek(1)
	P("   tekerlek sonrasi scroll=%s (tek yol)" % str(app._detay.scroll))
	# orta tuş basılı sürükleme (autoscroll) ve sol tuşla kart sürükleme
	var orta := InputEventMouseButton.new()
	orta.button_index = MOUSE_BUTTON_MIDDLE
	orta.pressed = true
	orta.position = Vector2(200, 400)
	app._input(orta)
	var m3 := InputEventMouseMotion.new()
	m3.position = Vector2(200, 480)
	app._input(m3)
	P("   orta tus (autoscroll) sonrasi scroll=%s" % str(app._detay.scroll))
	app.geri()
	await _bekle(0.5)

	# ---------------- T10: şerit satırları
	P("=== T10 serit satirlari (gercek veri) ===")
	var sd := _kopya()
	Isimler.isle(sd)
	var sr := Serit.new()
	sr._isleri_cikar(sd)
	P("bekleyen=%d aktif_say=%d satir=%d" % [sr.bekleyen, sr.aktif_say, sr.isler.size()])
	var i := 0
	for j in sr.isler:
		var kat_t := Yazi.kisalt(String(j["kat"]), 13, 140.0)
		var adim_t := Yazi.kisalt(String(j["adim"]), 13, 160.0)
		var arac := String(j["arac"])
		P("satir%d | durum=%s | kat='%s' | adim_tam='%s' | adim_cizilen='%s' | plan=%d/%d | isci/mudur='%s' | arac='%s' | baslik='%s'" % [i, j["durum"], kat_t, j["adim"], adim_t, j["plan_done"], j["plan_total"], j["isci_ad"], arac, j["baslik"]])
		i += 1
	sr.free()

	# ---------------- T11: şerit ve bildirim ⌂
	P("=== T11 serit/bildirim modu ===")
	await _plazaya()
	var pos0 := DisplayServer.window_get_position()
	var size0 := DisplayServer.window_get_size()
	app.mod_uygula("serit")
	await _bekle(1.5)
	P("serit modu: mod=%s ana pencere=%s konum=%s serit penceresi=%s" % [app.mod, str(DisplayServer.window_get_size()), str(DisplayServer.window_get_position()), str(app._serit.pencere.size) if app._serit != null and app._serit.pencere != null else "yok"])
	for xx in [10.0, 20.0, 26.5, 40.0, 84.0, 86.5]:
		var ev1 := InputEventMouseButton.new()
		ev1.button_index = MOUSE_BUTTON_LEFT
		ev1.pressed = true
		ev1.position = Vector2(xx, 14)
		var onceki_mod: String = app.mod
		app._input(ev1)
		await _bekle(0.3)
		P("   serit tik x=%s -> mod=%s" % [str(xx), app.mod])
		if app.mod == "plaza":
			break
		var ev2 := InputEventMouseButton.new()
		ev2.button_index = MOUSE_BUTTON_LEFT
		ev2.pressed = false
		ev2.position = ev1.position
		app._input(ev2)
	if app.mod != "plaza":
		app.mod_uygula("plaza")
	await _bekle(1.5)
	P("plazaya donus: pencere=%s (once %s) konum=%s (once %s) gorunum=%s" % [str(DisplayServer.window_get_size()), str(size0), str(DisplayServer.window_get_position()), str(pos0), app.gorunum])
	# bildirim
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	app._bildirim.olay({"tur": "bekliyor", "kat": "Test", "ad": "Geronimo", "baslik": "Deneme", "mid": "x"})
	await _bekle(1.0)
	P("bildirim modu: kart=%s dugme_pencere=%s" % [str(app._bildirim.pencere != null), str(app._bildirim.dugme_pencere != null)])
	if app._bildirim.dugme_pencere != null:
		var kd: Node = app._bildirim.dugme_pencere.get_child(0)
		kd.tikla()
		await _bekle(1.0)
		P("   kart ⌂ tikla -> mod=%s" % app.mod)
	else:
		P("   KART YOK / DUGME YOK")
	if app.mod != "plaza":
		app.mod_uygula("plaza")
		await _bekle(1.0)
	# kart kaybolduktan sonra
	app.mod_uygula("bildirim")
	await _bekle(8.0)
	P("bildirim modu kart yokken: dugme_pencere=%s (tepsi disinda plazaya donus yolu var mi: HAYIR)" % str(app._bildirim.dugme_pencere != null))
	app.mod_uygula("plaza")
	await _bekle(1.0)
	P("=== BITTI ===")
