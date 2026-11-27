extends SceneTree
## v10.2a (rol birincil ad): isle() ad/kisi_ad/serit_harf, detay başlığı, "Rolü değiştir…" menüsü, rol kaydı, görünüş tohumu.
## Gizli masaüstü (TR örnek): powershell -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v102a.gd
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
const ON_EK := "v102a_"
const FF := "C--Users-pc-oyun-pelus"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/%s%s.png" % [ON_EK, ad]))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _kayit_tam(t: String, px := -1) -> Dictionary:
	for k in Yazi.kayit:
		if String(k.get("m", "")) == t and (px < 0 or int(k.get("px", 0)) == px):
			return k
	return {}

func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

func _kontrast(a: Color, b: Color) -> float:
	var l1 := _lum(a)
	var l2 := _lum(b)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)

func _kisi_rect(mid: String) -> Rect2:
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["mid"]) == mid and String(e["kd"]["wid"]) == "":
				return e["rect"]
	return Rect2()

func _kisi_kd(mid: String) -> Dictionary:
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["mid"]) == mid and String(e["kd"]["wid"]) == "":
				return e["kd"]
	return {}

func _ff_mudurler(d: Dictionary) -> Array:
	for f in d["floors"]:
		if String(f["key"]) == FF:
			return f["managers"]
	return []

func _ozet(d: Dictionary) -> Dictionary:
	var o := {}
	for f in d["floors"]:
		for m in f["managers"]:
			o[String(m["id"])] = [String(m["ad"]), String(m["kisi_ad"]), String(m["rol"]), String(m["serit_harf"])]
	return o

func _ayar_oku() -> Dictionary:
	var f := FileAccess.open(app._ayar_yol, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

func _detay_kayit() -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app._detay.queue_redraw()
	app._detay._ic.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	var ay := _ayar_oku()
	ay.erase("serit_etiketleri")
	var fw := FileAccess.open(app._ayar_yol, FileAccess.WRITE)
	fw.store_string(JSON.stringify(ay))
	fw.close()
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.5)
	await _testler()
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	print("== isle: ad / kisi_ad / harf")
	var d := _guncel.duplicate(true)
	Isimler.isle(d)
	var ms := _ff_mudurler(d)
	var seritler: Array = []
	for m in ms:
		if String(m.get("rutbe", "")) == "serit" and String(m.get("serit", "")) != "":
			seritler.append(m)
	seritler.sort_custom(func(a, b): return int(a["sira"]) < int(b["sira"]))
	_kontrol("FF: en az 3 şerit yöneticisi (%d)" % seritler.size(), seritler.size() >= 3)
	for i in seritler.size():
		var m: Dictionary = seritler[i]
		var harf := char(65 + i)
		_kontrol("FF %s: ad = '%s · %s' (%s)" % [m["id"], harf, m["serit"], m["ad"]], String(m["ad"]) == "%s · %s" % [harf, m["serit"]] and String(m["serit_harf"]) == harf)
		_kontrol("FF %s: rol 'Şerit yöneticisi'" % m["id"], String(m["rol"]) == Dil.t("Şerit yöneticisi"))
		var temel := String(m["temel_ad"])
		_kontrol("FF %s: kisi_ad eski biçim (%s)" % [m["id"], m["kisi_ad"]], String(m["kisi_ad"]) == (temel if int(m["sira"]) == 1 else "%s #%d" % [temel, int(m["sira"])]))
	for m in ms:
		if bool(m.get("direktor", false)):
			_kontrol("FF direktör %s: ad '%s', rol Stüdyo Direktörü, harf boş, ★ yok" % [m["id"], m["ad"]], String(m["ad"]) == Dil.t("Direktör") and String(m["rol"]) == Dil.t("Stüdyo Direktörü") and String(m["serit_harf"]) == "" and String(m["ad"]).find("★") < 0)
		if String(m.get("rutbe", "")) == "" and not bool(m.get("direktor", false)):
			_kontrol("FF %s: rutbe boş -> ad = kisi_ad" % m["id"], String(m["ad"]) == String(m["kisi_ad"]) and String(m["serit_harf"]) == "")
	var d1 := _ozet(d)
	Isimler.isle(d)
	_kontrol("isle idempotent (aynı veri iki kez)", _ozet(d) == d1)
	var d2 := _guncel.duplicate(true)
	Isimler.isle(d2)
	Isimler.isle(d2)
	_kontrol("isle idempotent (taze kopya iki kez == bir kez)", _ozet(d2) == d1)

	print("== detay başlığı (m1)")
	var m1: Dictionary = app._mudur_bul("m1")
	var ad1 := String(m1["ad"])
	var kisi1 := String(m1["kisi_ad"])
	_kontrol("uygulama verisinde m1 ad '%s' kisi_ad '%s'" % [ad1, kisi1], ad1.find(" · ") == 1 and kisi1 != "" and ad1 != kisi1)
	app.detay_ac("m1")
	await _bekle(0.9)
	await _detay_kayit()
	var buyuk := _kayit_tam(ad1, 13)
	_kontrol("detay: büyük satır '%s' (13 px)" % ad1, buyuk.size() > 0)
	var ik_t := "%s · %s" % [kisi1, String(m1["rol"])]
	var ik := _kayit_tam(ik_t, 11)
	_kontrol("detay: ikincil satır '%s' (>= 11 px)" % ik_t, ik.size() > 0 and int(ik["px"]) >= 11)
	if ik.size() > 0:
		var kn := _kontrast(ik["fg"], ik["bg"])
		print("  ikincil satır kontrast %.2f" % kn)
		_kontrol("detay: ikincil satır kontrastı >= 4,5", kn >= 4.5)
	if buyuk.size() > 0:
		_kontrol("detay: büyük satır kontrastı >= 4,5", _kontrast(buyuk["fg"], buyuk["bg"]) >= 4.5)
	await _kaydet("detay_m1")
	app.geri()
	await _bekle(0.9)
	app.detay_ac("m6")
	await _bekle(0.9)
	await _detay_kayit()
	_kontrol("detay m6: ad 'Direktör' (★ yok) + direktör çipi", _kayit_tam(Dil.t("Direktör"), 13).size() > 0 and app._detay.direktor_cip_r.size.x > 20.0)
	await _kaydet("detay_m6")
	app.geri()
	await _bekle(0.9)

	print("== sağ tık menüsü")
	var mr := _kisi_rect("m1")
	_kontrol("plazada m1 rect'i var", mr.size.x > 0.0)
	app.fare_hareket(mr.get_center())
	app.menu_ac(mr.get_center())
	await _bekle(0.3)
	var adlar: Array = []
	for o in app._menu_ogeler:
		adlar.append(o["ad"])
	print("  menü: ", adlar)
	var ia := adlar.find(Dil.t("Adını değiştir…"))
	_kontrol("menü: 'Rolü değiştir…' var, 'Adını değiştir…'ün hemen altında", ia >= 0 and adlar.find(Dil.t("Rolü değiştir…")) == ia + 1)
	var rol_e := ""
	for o in app._menu_ogeler:
		if o["ad"] == Dil.t("Rolü değiştir…"):
			rol_e = String(o["eylem"])
	_kontrol("menü: eylem 'rol:m1'", rol_e == "rol:m1")
	await _kaydet("menu")
	app._menu_acik = false

	print("== rol kaydı")
	app.rol_kaydet("local_ff-oynanis", "Yeni Rol")
	var kay: Dictionary = (_ayar_oku().get("serit_etiketleri", {}) as Dictionary)
	_kontrol("kayıt test ayar dosyasında (%s)" % app._ayar_yol, String(kay.get("local_ff-oynanis", "")) == "Yeni Rol" and app._ayar_yol.find("test") >= 0)
	# okuyucu etiketi uygular; örnek veride bunu taklit et: serit alanı yeni etikete döner
	for m in _ff_mudurler(_guncel):
		if String(m["id"]) == "m1":
			m["serit"] = "Yeni Rol"
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(0.5)
	_kontrol("rol sonrası m1 ad '%s'" % String(app._mudur_bul("m1")["ad"]), String(app._mudur_bul("m1")["ad"]).ends_with(" · Yeni Rol"))
	app.rol_kaydet("local_ff-oynanis", "   ")
	kay = (_ayar_oku().get("serit_etiketleri", {}) as Dictionary)
	_kontrol("boş etiket kaydı siler", not kay.has("local_ff-oynanis"))
	for m in _ff_mudurler(_guncel):
		if String(m["id"]) == "m1":
			m["serit"] = "Oynanış"
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(0.5)
	_kontrol("boş -> otomatik etikete dönüş: m1 ad '%s'" % String(app._mudur_bul("m1")["ad"]), String(app._mudur_bul("m1")["ad"]).ends_with(" · Oynanış"))

	print("== görünüş tohumu")
	await _bekle(0.6)
	var kd := _kisi_kd("m1")
	var m1b: Dictionary = app._mudur_bul("m1")
	_kontrol("plaza: tohum = tohum_of(kisi_ad)", not kd.is_empty() and int(kd["tohum"]) == Modeller.tohum_of(String(m1b["kisi_ad"])))
	_kontrol("plaza: tohum ≠ tohum_of(ad) (rol değişince görünüş oynamaz)", Modeller.tohum_of(String(m1b["kisi_ad"])) != Modeller.tohum_of(String(m1b["ad"])))
	await _kaydet("plaza")
