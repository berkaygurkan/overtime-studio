extends SceneTree
## v10.2c (ofis sırası + arşiv, plaza zincir çipi + "kimde" bekleme rozeti).
## YALNIZ gizli masaüstünde: powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1|2 -Betik res://tools/ekran_goruntusu_v102c.gd
## Ornek 1 = TR fikstür (FF katı), Ornek 2 = EN fikstür (kat veriye göre seçilir). Görüntüler: shots/v102c_*.png
const GORUNUMLER := ["kapali", "kesit"]
var app: Control
var sonuc: Array = []
var taban: Dictionary
var hedef := ""

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _ekran(ad: String) -> void:
	await _kare(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/v102c_%s.png" % ad))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

func _kontrast(a: Color, b: Color) -> float:
	var l1 := _lum(a)
	var l2 := _lum(b)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

func _kat(d: Dictionary, key: String) -> Dictionary:
	for f in d.get("floors", []):
		if String(f.get("key", "")) == key:
			return f
	return {}

func _initialize() -> void:
	var en := OS.get_environment("OFIS_ORNEK").to_lower() == "en"
	if en and OS.get_environment("OFIS_DIL") == "":
		OS.set_environment("OFIS_DIL", "en")
	var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json" if en else "res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app.veri_kaynagi = func() -> Dictionary: return taban.duplicate(true)
	app.veri_ver(taban.duplicate(true))
	await _bekle(2.0)
	print("DIL=", "en" if Dil.en_mi() else "tr")
	# hedef kat: en çok şeritli (eşitlikte direktörlü) kat
	var en_iyi := -1
	for fl in app._veri.get("floors", []):
		var o := Zincir.ozet(fl, Bekleme.simdi())
		var puan := (o["seritler"] as Array).size() * 10 + (o["direktorler"] as Array).size()
		if puan > en_iyi:
			en_iyi = puan
			hedef = String(fl["key"])
	print("hedef kat: ", hedef)
	await _ofis_testi()
	await _plaza_testi()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _rank(m: Dictionary) -> int:
	if String(m.get("rutbe", "")) == "direktor" or bool(m.get("direktor", false)):
		return 0
	return 1 if String(m.get("rutbe", "")) == "serit" else 2

# ---------------------------------------------------------------- ofis
func _ofis_testi() -> void:
	print("== ofis")
	app.kat_ac(hedef)
	await _bekle(1.5)
	var ofis = app._ofis
	var fl := _kat(app._veri, hedef)
	var simdi := Bekleme.simdi()
	var oz := Zincir.ozet(fl, simdi)
	var gor: Array = ofis._gorunen()
	var etkin: Array = ofis._etkin()
	var arsiv: Array = ofis._arsivdekiler()
	var ids := []
	for m in gor:
		ids.append(String(m["id"]))
	print("görünen: ", ids, " etkin=", etkin.size(), " arşiv=", arsiv.size())
	_kontrol("diorama müdür sayısı 1..4 (%d)" % gor.size(), gor.size() <= 4 and gor.size() >= 1)
	var dir_var := (oz["direktorler"] as Array).size() > 0
	var ilk_dir := gor.size() > 0 and _rank(gor[0]) == 0
	if dir_var:
		_kontrol("direktör ilk masada", ilk_dir)
	else:
		_kontrol("katta direktör yok -> ilk masa direktör değil, en çok 3 masa", not ilk_dir and gor.size() <= 3)
	var son_no := -1
	var son_harf := ""
	var sira_ok := true
	var arsiv_gorunen := false
	for m in gor:
		var no := _rank(m)
		if no < son_no:
			sira_ok = false
		if no == 1:
			var h := String(m.get("serit_harf", ""))
			if son_no == 1 and h < son_harf:
				sira_ok = false
			son_harf = h
		son_no = no
		if String(m.get("state", "")) == "away" or Zincir.arsivde_mi(m, simdi):
			arsiv_gorunen = true
	_kontrol("sıra: direktör -> şeritler (harf artan) -> diğerleri", sira_ok)
	_kontrol("dioramada arşivdeki/away müdür yok", not arsiv_gorunen)
	var bekl := {}
	for m in fl.get("managers", []):
		if String(m.get("state", "")) == "away" or Zincir.arsivde_mi(m, simdi):
			bekl[String(m["id"])] = true
	var asay := 0
	for m in arsiv:
		if bekl.has(String(m["id"])):
			asay += 1
	_kontrol("arşiv listesi = away + arsivde_mi (%d / beklenen %d)" % [arsiv.size(), bekl.size()], arsiv.size() == bekl.size() and asay == bekl.size())
	var eski_say := 0
	var eski_gorunur := false
	for m in fl.get("managers", []):
		var t := String(m.get("title", ""))
		for v in ["v91", "v92", "v93", "v94", "v95"]:
			if t.find(v) >= 0:
				eski_say += 1
				if ids.has(String(m["id"])):
					eski_gorunur = true
	_kontrol("eski halkalar (v91-v95, %d adet) dioramada yok" % eski_say, not eski_gorunur)
	_kontrol("etkin + arşiv = kat müdürleri (%d + %d = %d)" % [etkin.size(), arsiv.size(), (fl.get("managers", []) as Array).size()], etkin.size() + arsiv.size() == (fl.get("managers", []) as Array).size())
	# masa/işçi kutuları çakışmaz
	var cak := 0
	var eng: Array = ofis._engeller
	for i in eng.size():
		for j in range(i + 1, eng.size()):
			if (eng[i]["ad"] in ["mudur", "isci"]) and (eng[j]["ad"] in ["mudur", "isci"]) and (eng[i]["r"] as Rect2).intersects(eng[j]["r"]):
				cak += 1
	_kontrol("masa ve işçi slotu kutuları çakışmıyor (%d çift, %d kutu)" % [cak, eng.size()], cak == 0)
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	ofis._ovr.queue_redraw()
	if ofis._liste:
		ofis._liste.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	var arsiv_dugme := false
	for k in Yazi.kayit:
		if String(k.get("m", "")) == Dil.t("Arşiv · %d") % arsiv.size():
			arsiv_dugme = true
	_kontrol("arşiv düğmesi '%s' (mevcut stil)" % (Dil.t("Arşiv · %d") % arsiv.size()), arsiv_dugme or arsiv.size() == 0)
	await _ekran("ofis_" + ("en" if Dil.en_mi() else "tr"))
	app.geri()
	await _bekle(1.0)

# ---------------------------------------------------------------- plaza
func _ciz_kayit() -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app._plaza._ovr.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false

func _plaza_testi() -> void:
	print("== plaza")
	app.mod_uygula("plaza")
	await _bekle(1.4)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _gecis_bekle()
		app.fare_hareket(Vector2(-1, -1))
		await _bekle(0.6)
		await _ciz_kayit()
		var pz = app._plaza
		print("BILGI olay kayıtları: ", app.olay_gorsel.kayitlar.size(), " ", str(app.olay_gorsel.kayitlar).substr(0, 400))
		var en_kucuk_px := 99
		var en_kucuk_kn := 99.0
		for e in pz.plaka_kayit:
			var key := String(e["key"])
			var fl := _kat(app._veri, key)
			var oz := Zincir.ozet(fl, Bekleme.simdi())
			var d := (oz["direktorler"] as Array).size()
			var s := (oz["seritler"] as Array).size()
			var w := int(oz["calisan_isci"])
			var ad := String(e["ad"])
			var zr: Rect2 = e["zincir"]
			if d == 0 and s == 0:
				_kontrol("[%s] %s: direktör/şerit yok -> çip yok" % [v, ad], zr.size.x == 0.0 and String(e["zincir_metin"]) == "")
			else:
				var tp: Array = []
				if d > 0:
					tp.append("★%d" % d)
				if s > 0:
					tp.append(str(s))
				tp.append(str(w))
				var bek := " ▸ ".join(tp)
				_kontrol("[%s] %s: çip metni '%s' (kayıt '%s')" % [v, ad, bek, e["zincir_metin"]], String(e["zincir_metin"]) == bek and zr.size.x > 20.0)
				var cak := ""
				for r in e["rects"]:
					if r != zr and (r as Rect2).size.x > 0.0 and zr.intersects(r):
						cak += str(r) + " "
				_kontrol("[%s] %s: çip ad plakası/rozetlerle çakışmıyor ('%s')" % [v, ad, cak.strip_edges()], cak == "")
				_kontrol("[%s] %s: çip ekranda (%s)" % [v, ad, str(zr)], zr.position.x >= 0.0 and zr.end.x <= 420.0)
				var ok_px := false
				for kk in Yazi.kayit:
					if String(kk["m"]) in [str(d), str(s), str(w)] and (kk["bg"] as Color).is_equal_approx(Yazi.KOYU):
						ok_px = true
						en_kucuk_px = mini(en_kucuk_px, int(kk["px"]))
						en_kucuk_kn = minf(en_kucuk_kn, _kontrast(kk["fg"], kk["bg"]))
				_kontrol("[%s] %s: çip sayıları yazı kaydında" % [v, ad], ok_px)
			var bm := String(e["bekle_metin"])
			if bm != "":
				var en_eski: Dictionary = {}
				var en_y := -1.0
				for m in fl.get("managers", []):
					var y := Bekleme.yas_sn(m)
					if y >= 0.0 and y > en_y:
						en_y = y
						en_eski = m
				var h := String(en_eski.get("serit_harf", ""))
				if h == "":
					h = String(en_eski.get("ad", "")).split(" ")[0].substr(0, 8)
				_kontrol("[%s] %s: bekleme rozeti '%s' ' · %s' ile bitiyor" % [v, ad, bm, h], bm.ends_with(" · " + h) and h != "")
		_kontrol("[%s] çip en küçük px >= 11 (%d)" % [v, en_kucuk_px], en_kucuk_px >= 11 and en_kucuk_px != 99)
		_kontrol("[%s] çip en düşük kontrast >= 4,5 (%.2f)" % [v, en_kucuk_kn], en_kucuk_kn >= 4.5)
		print("BILGI [%s] en küçük px=%d, en düşük kontrast=%.2f" % [v, en_kucuk_px, en_kucuk_kn])
		await _ekran("plaza_" + v)
