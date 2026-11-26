extends SceneTree
## QA v5 tıklama/kaydırma/şerit taraması. YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/qa5_ek.gd -Zaman 240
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
	# ---- E1: ofis'te kat başına görünen/gizli oturumlar (gerçek veri)
	P("=== E1 ofiste gorunen oturumlar (gercek veri) ===")
	for f in gercek["floors"]:
		var key := String(f["key"])
		var ad := String(f["name"])
		app.kat_ac(key)
		await _bekle(0.5)
		# dup anahtar: _floor_bul ilkini verir; ofis_floor adını yaz
		var ofis_ad := String(app._ofis.floor_d.get("name", "?"))
		var gor: Array = []
		for s in app._ofis._satirlar:
			gor.append(String(s["m"]["title"]).substr(0, 30))
		var tum := 0
		var aktif := 0
		var away := 0
		for m in app._ofis.floor_d["managers"]:
			tum += 1
			if m["state"] == "away":
				away += 1
			else:
				aktif += 1
		P("kat '%s' -> ofis '%s': yonetici=%d aktif=%d arsiv=%d | ofiste kart=%d" % [ad, ofis_ad, tum, aktif, away, app._ofis._satirlar.size()])
		await _plazaya()
	# ---- E2: indeks bazlı kaydırma, veri yenilenince ekrandaki katlar kayar
	P("=== E2 kaydirma konumu veri yenilenince ===")
	_ver(_sentetik(_kopya(), 3))
	await _bekle(0.8)
	await _plazaya()
	app.fare_tekerlek(-1)
	app.fare_tekerlek(-1)
	await _bekle(0.3)
	var once: Array = []
	for k in _katlar():
		once.append(String(k["ad"]))
	P("off=%d once gorunen=%s" % [app._plaza._off, str(once)])
	var d2 := _sentetik(_kopya(), 3)
	# en alttaki sentetik kat en son-aktif olsun: sıralamada başa geçer (gerçek tarama davranışı)
	var fl: Array = d2["floors"]
	var son: Dictionary = fl[fl.size() - 1]
	fl.remove_at(fl.size() - 1)
	fl.insert(0, son)
	_ver(d2)
	await _bekle(0.6)
	var sonra: Array = []
	for k in _katlar():
		sonra.append(String(k["ad"]))
	P("bir kat basa gecti -> off=%d sonra gorunen=%s" % [app._plaza._off, str(sonra)])
	# ---- E3: ofiste açıkken sıra değişimi (mevcut katı silmeden)
	P("=== E3 ofiste iken siralama degisimi ===")
	_ver(_kopya())
	await _bekle(0.6)
	await _plazaya()
	app.kat_ac("C--Users-pc-ugrak")
	await _bekle(0.5)
	var d3 := _kopya()
	(d3["floors"] as Array).reverse()
	_ver(d3)
	await _bekle(0.5)
	P("Ugrak ofisteyken kat sirasi ters: gorunum=%s ofis_kat=%s" % [app.gorunum, String(app._ofis.floor_d.get("name", "-"))])
	# detayda iken oturum silinirse
	var m_id := ""
	for f in gercek["floors"]:
		if String(f["name"]) == "Uğrak":
			m_id = String(f["managers"][0]["id"])
	app.detay_ac(m_id)
	await _bekle(0.5)
	var d4 := _kopya()
	for f in d4["floors"]:
		if String(f["name"]) == "Uğrak":
			(f["managers"] as Array).remove_at(0)
	_ver(d4)
	await _bekle(0.5)
	P("detayda oturum kayboldu: gorunum=%s" % app.gorunum)
	await _plazaya()
	_ver(_kopya())
	await _bekle(0.5)
	# ---- E4: şerit görüntüsü
	P("=== E4 serit goruntusu ===")
	app.mod_uygula("serit")
	await _bekle(2.0)
	if app._serit != null and app._serit.pencere != null:
		var img: Image = app._serit.pencere.get_texture().get_image()
		var yol := ProjectSettings.globalize_path("res://shots/qa5_serit_0.png")
		img.save_png(yol)
		P("serit goruntusu: %s %s" % [yol, str(img.get_size())])
		# her satırı sırayla göster
		for ix in app._serit.isler.size():
			app._serit._idx = ix
			app._serit._kay = 1.0
			app._serit.queue_redraw()
			await _bekle(0.3)
			var im2: Image = app._serit.pencere.get_texture().get_image()
			im2.save_png(ProjectSettings.globalize_path("res://shots/qa5_serit_%d.png" % (ix + 1)))
			P("   satir %d kaydedildi" % (ix + 1))
	app.mod_uygula("plaza")
	await _bekle(1.0)
	P("=== BITTI ===")
