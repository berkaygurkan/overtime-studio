extends SceneTree
## v10.1b (ofis + detay): Fable Stüdyo Direktörü — direktör masası + halı, direktör kıyafeti, detay çipleri, giriş yürüyüşü.
## Gizli masaüstü (EN fikstür): powershell -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_goruntusu_v101b.gd   (TR: $env:OFIS_DIL="tr" ile)
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
const ON_EK := "v101b_"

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

func _kayit_bul(t: String) -> Dictionary:
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return k
	return {}

func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

func _kontrast(a: Color, b: Color) -> float:
	var l1 := _lum(a)
	var l2 := _lum(b)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)

func _ciz_bekle() -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	var ofis_gorunur: bool = app._ofis.visible
	if app.gorunum == "detay":
		app._ofis.visible = false
		app._detay.queue_redraw()
		app._detay._ic.queue_redraw()
	else:
		app._ofis.queue_redraw()
		if app._ofis._ovr:
			app._ofis._ovr.queue_redraw()
		if app._ofis._liste:
			app._ofis._liste.queue_redraw()
	await _bekle(0.5)
	app._ofis.visible = ofis_gorunur
	Yazi.kayit_acik = false

func _kat_key_of(mid: String) -> String:
	for f in _guncel["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return String(f["key"])
	return ""

func _kisi_bul(ofis, mid: String, wid: String) -> Node3D:
	for s in ofis._ist:
		if wid != "" and String(s.get("wid", "")) == wid:
			return s["k"]
		if wid == "" and bool(s.get("mudur", false)) and String(s.get("mid", "")) == mid:
			return s["k"]
	return null

func _altin_say(n: Node, renk: Color) -> int:
	var say := 0
	if n is MeshInstance3D and (n as MeshInstance3D).material_override is ShaderMaterial:
		var c = ((n as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("col")
		if c is Color and (c as Color).is_equal_approx(renk):
			say += 1
	for ch in n.get_children():
		say += _altin_say(ch, renk)
	return say

func _initialize() -> void:
	var yol := "res://tests/fixtures/ornek_model_en.json"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	var f := FileAccess.open(yol, FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.5)
	await _testler()
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	print("== Moonlight Games ofisi (direktör)")
	app.kat_ac(_kat_key_of("m5"))
	await _bekle(1.2)
	var ofis = app._ofis
	var b0: Dictionary = ofis.direktor_giris_bilgi()
	_kontrol("moonlight: direktör = m5 (%s)" % String(b0["direktor"]), String(b0["direktor"]) == "m5")
	_kontrol("moonlight: DirektorMasasi düğümü var", bool(b0["masa_var"]))
	_kontrol("moonlight: DirektorHali düğümü var", bool(b0["hali_var"]))
	var k5 := _kisi_bul(ofis, "m5", "")
	_kontrol("moonlight: m5 kişisi model=fable", k5 != null and String(k5.get_meta("model", "")) == "fable")
	_kontrol("moonlight: m5 kişisinde altın öğeler (kravat+gözlük >= 4 parça)", k5 != null and _altin_say(k5, Modeller.DIREKTOR_ALTIN) >= 4)
	_kontrol("moonlight: m5 kişisinde mor ceket parçaları", k5 != null and _altin_say(k5, Modeller.DIREKTOR_MOR) >= 1)
	var masa_pozu: Vector3 = k5.global_position
	_kontrol("moonlight: giriş yolu en az 6 nokta (%d)" % (b0["yol"] as Array).size(), (b0["yol"] as Array).size() >= 6)
	await _ciz_bekle()
	_kontrol("ofis kartı: direktör adı '★ ' ile", _kayit_bul("★ " + String(ofis._etkin()[0].get("ad", ""))).size() > 0)
	var rol_k := _kayit_bul(Dil.t("Stüdyo Direktörü"))
	_kontrol("ofis kartı: rol çipi '%s'" % Dil.t("Stüdyo Direktörü"), rol_k.size() > 0)
	if rol_k.size() > 0:
		var kn := _kontrast(rol_k["fg"], rol_k["bg"])
		print("  rol çipi kontrast %.2f" % kn)
		_kontrol("ofis kartı: rol çipi kontrastı >= 4,5", kn >= 4.5)
	await _kaydet("moonlight_ofis")
	# v10.1: hiçbir işçi balonu direktörün başını örtmez
	var dt: Vector2 = ofis.dir_tepe_son
	print("  dir_tepe=", dt, " balonlar=", ofis.balon_kaydi)
	var ortuyor := 0
	for bk in ofis.balon_kaydi:
		if String(bk["wid"]) != "" and Rect2(bk["m"] - Vector2(13, 13), Vector2(26, 26)).intersects(Rect2(ofis.dir_rect_son.position, Vector2(ofis.dir_rect_son.size.x, ofis.dir_rect_son.size.y * 0.7))):
			ortuyor += 1
	var bas_ortu := 0
	for bk in ofis.balon_kaydi:
		var br2 := Rect2(bk["m"] - Vector2(13, 13), Vector2(26, 26))
		for o in ofis._kisiler:
			if o.has("rect") and String(o["wid"]) != String(bk["wid"]) and br2.intersects(Rect2(o["rect"].position, Vector2(o["rect"].size.x, o["rect"].size.y * 0.7))):
				bas_ortu += 1
	print("  başka birinin başını örten balon: ", bas_ortu)
	_kontrol("ofis: işçi balonu direktörün başını örtmüyor (%d balon)" % ofis.balon_kaydi.size(), ortuyor == 0 and dt != Vector2.ZERO)
	# giriş yürüyüşü
	var ok: bool = ofis.direktor_giris("m5")
	_kontrol("direktor_giris('m5') true", ok)
	await _bekle(0.5)
	var b1: Dictionary = ofis.direktor_giris_bilgi()
	_kontrol("giriş: yürüyor (%s)" % String(b1["durum"]), String(b1["durum"]) == "yuruyor" and bool(b1["yuruyor"]))
	var yarida: Vector3 = b1["kisi"]
	_kontrol("giriş: kişi masadan uzakta (%.2f)" % yarida.distance_to(masa_pozu), yarida.distance_to(masa_pozu) > 0.6)
	_kontrol("giriş: ikinci çağrı (sürerken) false", not ofis.direktor_giris("m5"))
	await _kaydet("moonlight_yuruyor")
	await _bekle(2.0)
	var b2: Dictionary = ofis.direktor_giris_bilgi()
	var son: Vector3 = b2["kisi"]
	_kontrol("giriş: ~2,5 sn sonra masada (%s, mesafe %.3f)" % [String(b2["durum"]), son.distance_to(masa_pozu)], String(b2["durum"]) == "masada" and not bool(b2["yuruyor"]) and son.distance_to(masa_pozu) < 0.05)
	_kontrol("giriş: poz geri geldi (otur_yaz/yaslan/ayakta_izle)", String(k5.get_meta("poz")) != "ayakta")
	_kontrol("giriş: sayaç 1", int(b2["sayac"]) == 1)
	_kontrol("direktor_giris(başka id) false", not ofis.direktor_giris("m1"))
	await _bekle(0.5)

	print("== detay m5")
	app.detay_ac("m5")
	await _bekle(0.9)
	await _ciz_bekle()
	await _kaydet("detay_m5")
	var det = app._detay
	_kontrol("detay m5: direktör çipi rect'i var", det.direktor_cip_r.size.x > 20.0)
	var dc := _kayit_bul("★ " + Dil.t("Stüdyo Direktörü"))
	_kontrol("detay m5: çip metni '★ %s'" % Dil.t("Stüdyo Direktörü"), dc.size() > 0)
	if dc.size() > 0:
		var kn2 := _kontrast(dc["fg"], dc["bg"])
		print("  detay çip kontrast %.2f" % kn2)
		_kontrol("detay m5: direktör çipi kontrastı >= 4,5", kn2 >= 4.5)
	_kontrol("detay m5: model çipi rect'i var", det.model_cip_r.size.x > 10.0)
	var mc := _kayit_bul("Fable")
	_kontrol("detay m5: model çipi 'Fable'", mc.size() > 0)
	if mc.size() > 0:
		_kontrol("detay m5: model çipi kontrastı >= 4,5", _kontrast(mc["fg"], mc["bg"]) >= 4.5)
	_kontrol("detay m5: çipler Kariyer düğmesiyle çakışmıyor", not det.direktor_cip_r.intersects(det.model_cip_r))
	app.geri()
	await _bekle(0.9)
	app.geri()
	await _bekle(0.9)

	print("== Coffee Shop ofisi (Fable işçi w8)")
	app.kat_ac(_kat_key_of("m3"))
	await _bekle(1.2)
	ofis = app._ofis
	var b3: Dictionary = ofis.direktor_giris_bilgi()
	_kontrol("coffee: direktör öğesi yok (masa/halı)", not bool(b3["masa_var"]) and not bool(b3["hali_var"]) and String(b3["direktor"]) == "")
	var kw8 := _kisi_bul(ofis, "m3", "w8")
	_kontrol("coffee: w8 kişisi model=fable (kıyafet)", kw8 != null and String(kw8.get_meta("model", "")) == "fable")
	var m3k := _kisi_bul(ofis, "m3", "")
	_kontrol("coffee: opus müdür m3 direktör kıyafetinde DEĞİL", m3k != null and String(m3k.get_meta("model", "")) == "opus")
	_kontrol("coffee: direktor_giris('m3') false", not ofis.direktor_giris("m3"))
	await _ciz_bekle()
	await _kaydet("coffee_ofis")
	app.detay_ac("m3")
	await _bekle(0.9)
	app._ofis.visible = false
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app._detay.queue_redraw()
	app._detay._ic.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	app._ofis.visible = true
	_kontrol("detay m3 (opus): direktör çipi yok, model çipi var", app._detay.direktor_cip_r.size.x == 0.0 and app._detay.model_cip_r.size.x > 10.0)
	_kontrol("detay m3: Opus çipi metni", _kayit_bul("Opus").size() > 0)
	app._detay.kay.ofs = app._detay.kay.maks()
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app._ofis.visible = false
	app._detay._ic.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	app._ofis.visible = true
	_kontrol("detay m3: Fable işçi satırında '★ ' öneki", _kayit_bul("★ ").size() > 0)
	app._detay.kay.ofs = 0.0
	app.geri()
	await _bekle(0.9)
	app.geri()
	await _bekle(0.9)

	print("== Space Cat ofisi (direktör yok)")
	app.kat_ac(_kat_key_of("m1"))
	await _bekle(1.2)
	ofis = app._ofis
	var b4: Dictionary = ofis.direktor_giris_bilgi()
	_kontrol("spacecat: direktör masası/halı YOK", not bool(b4["masa_var"]) and not bool(b4["hali_var"]) and String(b4["direktor"]) == "")
	_kontrol("spacecat: direktor_giris('m1') false", not ofis.direktor_giris("m1"))
	_kontrol("spacecat: giriş sayacı 0", int(ofis.direktor_giris_bilgi()["sayac"]) == 0)
	await _ciz_bekle()
	_kontrol("spacecat: '★ ' yazısı yok", _kayit_bul("★").size() == 0)
	_kontrol("spacecat: 'Studio Director' rol çipi yok", _kayit_bul(Dil.t("Stüdyo Direktörü")).size() == 0)
	await _kaydet("spacecat_ofis")
	app.geri()
	await _bekle(0.9)
