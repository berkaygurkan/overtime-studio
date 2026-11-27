extends SceneTree
## v10.2b (zincir görünümü): detay "Bağlı:" + "ALT OTURUMLAR", Ekip ağacı kâğıt kartı, açılışlar (düğme / sağ tık / tepsi), şerit yolu.
## Gizli masaüstü: powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_detay_zincir.gd   (TR)
##                 powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_detay_zincir.gd   (EN; direktör başka katta)
## Kat/oturum kimlikleri veriden bulunur (TR FF katı m6 direktör; EN Moonlight katı m5 direktör, şeritler Space Cat katında). Görüntüler: shots/v102b_*.png
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var _kayit: Array = []
var en := false
var min_px := 99
var min_kontrast := 99.0
const ON_EK := "v102b_"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n := 4) -> void:
	for i in n:
		await process_frame

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(3)

func _kaydet(ad: String) -> void:
	await _kare(3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/%s%s%s.png" % [ON_EK, "en_" if en else "", ad]))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _topla(cizimler: Array) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	for c in cizimler:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()

## Kayıtlı yazı (tam metin) ya da {}.
func _yazi(t: String, px := -1) -> Dictionary:
	for k in _kayit:
		if String(k.get("m", "")) == t and (px < 0 or int(k.get("px", 0)) == px):
			return k
	return {}

## Yeni yazı: çizilmiş, px >= 11, kontrast >= 4,5; ölçülen en küçük değerleri tutar.
func _yeni_yazi(ad: String, t: String, px := -1) -> bool:
	var k := _yazi(t, px)
	if k.is_empty():
		_kontrol("%s: '%s' çizildi" % [ad, t], false)
		return false
	var kn := Yazi.oran(k["fg"], k["bg"])
	min_px = mini(min_px, int(k["px"]))
	min_kontrast = minf(min_kontrast, kn)
	_kontrol("%s: '%s' px %d >= 11, kontrast %.2f >= 4,5" % [ad, t, int(k["px"]), kn], int(k["px"]) >= 11 and kn >= 4.5)
	return true

func _mudur(d: Dictionary, mid: String) -> Dictionary:
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return m
	return {}

func _kat_of(d: Dictionary, mid: String) -> Dictionary:
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return f
	return {}

func _tikla(p: Vector2) -> void:
	app.fare_hareket(p)
	app.fare_tikla(p, MOUSE_BUTTON_LEFT)
	await _gecis_bekle()

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d.duplicate(true))

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")
	en = OS.get_environment("OFIS_ORNEK") == "en"
	var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json" if en else "res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.5)
	app.yogunluk_zorla("normal", false)
	await _testler()
	var kotu := sonuc.count(false)
	print("OLCUM: en küçük px=%d, en düşük kontrast=%.2f" % [min_px, min_kontrast])
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	var taban := _guncel.duplicate(true)
	var d := taban.duplicate(true)
	Isimler.isle(d)
	# --- veriden kimlikler
	var dir_mid := ""
	var dir_lid := ""
	var dir_kat := ""
	var dir_kat_ad := ""
	for fl in d["floors"]:
		for m in fl["managers"]:
			if String(m.get("rutbe", "")) == "direktor" and dir_mid == "":
				dir_mid = String(m["id"])
				dir_lid = String(m["local_id"])
				dir_kat = String(fl["key"])
				dir_kat_ad = String(fl["name"])
	_kontrol("veride direktör bulundu (%s, kat %s)" % [dir_mid, dir_kat_ad], dir_mid != "")
	var seritler: Array = []   # direktörün doğrudan alt oturumları (tüm katlar)
	for fl in d["floors"]:
		for m in fl["managers"]:
			if String(m.get("ust", "")) == dir_lid:
				seritler.append(m)
	var isci_serit := ""   # işçisi olan şerit
	var bekleyen_serit := ""
	for m in seritler:
		if (m["workers"] as Array).size() > 0 and isci_serit == "":
			isci_serit = String(m["id"])
		if String(m["state"]) == "waiting" and bekleyen_serit == "":
			bekleyen_serit = String(m["id"])
	_kontrol("direktörün %d alt oturumu; işçili şerit %s, bekleyen şerit %s" % [seritler.size(), isci_serit, bekleyen_serit], seritler.size() >= 3 and isci_serit != "" and bekleyen_serit != "")

	# ============================================================ 1) detay: direktör -> ALT OTURUMLAR
	print("== detay: direktör ALT OTURUMLAR")
	app.detay_ac(dir_mid)
	await _gecis_bekle()
	app._detay.scroll = app._detay.max_scroll
	await _kare(3)
	await _topla([app._detay, app._detay._ic])
	_kontrol("direktör detayında 'Bağlı:' yok (üstü yok)", app._detay.bagli_r.size.x == 0.0)
	var alt_t := Dil.t("ALT OTURUMLAR · %d") % seritler.size()
	_yeni_yazi("direktör detayı", alt_t, 12)
	_kontrol("alt_say = %d (hepsi: %d)" % [app._detay.alt_say, seritler.size()], app._detay.alt_say == seritler.size())
	var hepsi := true
	for m in seritler:
		hepsi = hepsi and app._detay.alt_rect.has(String(m["id"]))
	_kontrol("her alt oturum için satır var (%d)" % app._detay.alt_rect.size(), hepsi and app._detay.alt_rect.size() == seritler.size())
	var ic_r := Rect2(app._detay._ic.position, app._detay._ic.size)
	var gorunur_say := 0
	for k in app._detay.alt_rect:
		var rr: Rect2 = app._detay.alt_rect[k]
		if ic_r.encloses(Rect2(rr.position + app._detay._ic.position, rr.size)):
			gorunur_say += 1
	_kontrol("sonuna kaydırınca satırların hepsi kart içinde görünür (%d)" % gorunur_say, gorunur_say == app._detay.alt_rect.size())
	var ilk_ad := ""
	for m in seritler:
		if String(m["id"]) == isci_serit:
			ilk_ad = String(m["ad"])
			if _kat_of(d, String(m["id"]))["key"] != dir_kat:
				ilk_ad = "%s · %s" % [_kat_of(d, String(m["id"]))["name"], ilk_ad]
	_yeni_yazi("direktör detayı satır", ilk_ad, 12)
	await _kaydet("detay_direktor")

	# ------------------------------------------------------------ iki tık: direktör -> şerit satırı -> şerit detayında işçi listesi
	print("== iki tık: direktör -> şerit -> işçi")
	var rs: Rect2 = app._detay.alt_rect[isci_serit]
	await _tikla(rs.get_center() + app._detay._ic.position)
	_kontrol("1. tık: şerit detayı açıldı (%s)" % app._mid, app.gorunum == "detay" and app._mid == isci_serit)
	app._detay.scroll = app._detay.max_scroll
	await _kare(3)
	await _topla([app._detay, app._detay._ic])
	var isci_say := (app._mudur_bul(isci_serit)["workers"] as Array).size()
	_kontrol("şerit detayında işçi listesi çizildi (%d işçi)" % app._detay.isci_rect.size(), app._detay.isci_rect.size() == isci_say and isci_say > 0)
	# --- Bağlı satırı (üste dönüş)
	app._detay.scroll = 0.0
	await _kare(3)
	await _topla([app._detay, app._detay._ic])
	_kontrol("şerit detayında 'Bağlı:' satırı var", app._detay.bagli_r.size.x > 0.0)
	_yeni_yazi("şerit detayı", Dil.t("Bağlı: "), 12)
	var um: Dictionary = _mudur(d, String(_mudur(d, isci_serit)["ust_mid"]))
	var um_ad := String(um["ad"])
	if String(_kat_of(d, String(um["id"]))["key"]) != String(_kat_of(d, isci_serit)["key"]):
		um_ad = "%s · %s" % [_kat_of(d, String(um["id"]))["name"], um_ad]
	_yeni_yazi("şerit detayı", um_ad, 12)
	await _kaydet("detay_serit_bagli")
	await _tikla(app._detay.bagli_r.get_center() + app._detay._ic.position)
	_kontrol("'Bağlı:' tıklanınca üstün (direktör) detayı açıldı (%s)" % app._mid, app.gorunum == "detay" and app._mid == dir_mid)

	# ------------------------------------------------------------ üst veride yok -> gri başlık, tıklanmaz
	print("== üst veride yok: gri başlık")
	var d2 := taban.duplicate(true)
	for fl in d2["floors"]:
		for m in fl["managers"]:
			if String(m["id"]) == isci_serit:
				m["ust_mid"] = ""
				m["ust_baslik"] = "Stüdyo direktörü (eski)" if not en else "Studio director (old)"
	_ver(d2)
	await _bekle(0.6)
	app.detay_ac(isci_serit)
	await _gecis_bekle()
	app._detay.scroll = 0.0
	await _topla([app._detay, app._detay._ic])
	_kontrol("ust_mid boş: 'Bağlı:' tıklanamaz (bagli_r boş)", app._detay.bagli_r.size.x == 0.0)
	var gri := _yazi(Dil.t("Bağlı: ") + ("Studio director (old)" if en else "Stüdyo direktörü (eski)"), 12)
	_kontrol("ust_mid boş: gri başlık çizildi", not gri.is_empty())
	if not gri.is_empty():
		var gk := Yazi.oran(gri["fg"], gri["bg"])
		min_kontrast = minf(min_kontrast, gk)
		min_px = mini(min_px, int(gri["px"]))
		_kontrol("gri başlık kontrast %.2f >= 4,5, rengi #6b6b6b" % gk, gk >= 4.5 and gri["fg"] == Color("6b6b6b"))
	await _kaydet("detay_bagli_gri")
	_ver(taban.duplicate(true))
	await _bekle(0.6)

	# ------------------------------------------------------------ arşivdeki alt oturumlar soluk
	print("== arşivdeki alt oturumlar (çocuklu halka)")
	var arsivli := ""   # alt oturumu arşivde olan müdür
	for fl in d["floors"]:
		for m in fl["managers"]:
			for fl2 in d["floors"]:
				for c in Zincir.cocuklar(fl2, String(m.get("local_id", ""))):
					if arsivli == "" and Zincir.arsivde_mi(c, Bekleme.simdi()):
						arsivli = String(m["id"])
	_kontrol("arşivde alt oturumu olan müdür bulundu (%s)" % arsivli, arsivli != "")
	if arsivli != "":
		app.detay_ac(arsivli)
		await _gecis_bekle()
		app._detay.scroll = app._detay.max_scroll
		await _kare(3)
		await _topla([app._detay, app._detay._ic])
		var aad := ""
		var asay := 0
		for fl2 in d["floors"]:
			for c in Zincir.cocuklar(fl2, String(_mudur(d, arsivli)["local_id"])):
				if Zincir.arsivde_mi(c, Bekleme.simdi()) and aad == "":
					aad = String(c["ad"])
					if String(fl2["key"]) != String(_kat_of(d, arsivli)["key"]):
						aad = "%s · %s" % [fl2["name"], aad]
				asay += 1
		var ak := _yazi(aad, 12)
		_kontrol("arşivdeki alt oturum '%s' gri yazıyla çizildi" % aad, not ak.is_empty() and ak["fg"] == Color("5f5f5f"))
		if not ak.is_empty():
			var akn := Yazi.oran(ak["fg"], ak["bg"])
			min_kontrast = minf(min_kontrast, akn)
			_kontrol("arşiv satırı kontrast %.2f >= 4,5" % akn, akn >= 4.5)
		await _kaydet("detay_arsivli_alt")

	# ============================================================ 2) fazlası: "+N daha · Ekip ağacı"
	print("== 6'dan fazla alt oturum: +N daha")
	var d3 := taban.duplicate(true)
	var sablon: Dictionary = {}
	var hedef_kat: Dictionary = {}
	for fl in d3["floors"]:
		if String(fl["key"]) == dir_kat:
			hedef_kat = fl
	for m in hedef_kat["managers"]:
		if String(m.get("rutbe", "")) == "" and String(m["state"]) == "away":
			sablon = m
	if sablon.is_empty():
		sablon = (hedef_kat["managers"] as Array)[0]
	var simdi := float(taban["now"])
	for i in 20:
		var x: Dictionary = sablon.duplicate(true)
		x["id"] = "x%d" % i
		x["local_id"] = "local_x%d" % i
		x["ust"] = dir_lid
		x["ust_mid"] = dir_mid
		x["rutbe"] = ""
		x["serit"] = ""
		x["state"] = "working"
		x["last_active"] = simdi - 30.0 * i
		x["cocuk_say"] = 0
		x["torun_etkin"] = false
		x["workers"] = []
		x["title"] = "Extra %d" % i
		x["guncel_is"] = "Extra %d" % i
		(hedef_kat["managers"] as Array).append(x)
	_ver(d3)
	await _bekle(0.8)
	app.detay_ac(dir_mid)
	await _gecis_bekle()
	app._detay.scroll = app._detay.max_scroll
	await _kare(3)
	await _topla([app._detay, app._detay._ic])
	var toplam_alt := seritler.size() + 20
	_kontrol("alt_say %d (beklenen %d), satır en çok 6 (%d)" % [app._detay.alt_say, toplam_alt, app._detay.alt_rect.size()], app._detay.alt_say == toplam_alt and app._detay.alt_rect.size() == 6)
	_yeni_yazi("direktör detayı", Dil.t("+%d daha · Ekip ağacı") % (toplam_alt - 6), 12)
	await _kaydet("detay_daha")
	var ekip_h := {}
	for h in app._detay._hedefler:
		if String(h.get("tip", "")) == "ekip":
			ekip_h = h
	_kontrol("'+N daha · Ekip ağacı' tıklanabilir (tip ekip)", not ekip_h.is_empty())
	if not ekip_h.is_empty():
		await _tikla((ekip_h["r"] as Rect2).get_center())
		_kontrol("'+N daha' -> Ekip ağacı açıldı (görünüm %s)" % app.gorunum, app.gorunum == "ekip")
	# --- 15 düğüm sınırı + "+N daha"
	await _topla([app._ekip, app._ekip._ic])
	var ag: Dictionary = app._ekip._agac
	var sat: Array = ag["satirlar"]
	_kontrol("ağaç %d düğüm (<= 15), daha %d" % [sat.size(), int(ag["daha"])], sat.size() == 15 and int(ag["daha"]) == int(ag["toplam"]) - 15 and int(ag["daha"]) > 0)
	_yeni_yazi("ekip ağacı (taşma)", Dil.t("+%d daha") % int(ag["daha"]), 12)
	await _kaydet("ekip_tasma")
	app.geri()
	await _gecis_bekle()
	_kontrol("Ekip ağacından geri: detaya (%s)" % app.gorunum, app.gorunum == "detay")
	app.geri()
	await _gecis_bekle()
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	if app.gorunum != "plaza":
		app._gorunum_ayarla("plaza")
		await _gecis_bekle()

	# ============================================================ 3) Ekip ağacı
	print("== Ekip ağacı")
	app.ekip_agaci_ac("")
	await _gecis_bekle()
	_kontrol("ekip_agaci_ac(): görünüm ekip", app.gorunum == "ekip")
	_kontrol("kat boşsa direktörün katı (%s)" % app._ekip.kat_key, app._ekip.kat_key == dir_kat)
	await _topla([app._ekip, app._ekip._ic])
	ag = app._ekip._agac
	sat = ag["satirlar"]
	var sevler := {}
	for s in sat:
		sevler[int(s["seviye"])] = true
	_kontrol("ağaç 3 seviye (%s), %d düğüm <= 15" % [str(sevler.keys()), sat.size()], sevler.has(0) and sevler.has(1) and sevler.has(2) and sat.size() <= 15)
	var kat := _kat_of(d, dir_mid)
	var oz := Zincir.ozet(kat, Bekleme.simdi())
	var an: int = (oz["arsiv"] as Array).size()
	_kontrol("'arşiv · N' sayısı veriyle aynı (%d)" % an, (ag["arsiv"] as Array).size() == an)
	_yeni_yazi("ekip ağacı", Dil.t("arşiv · %d") % an, 12)
	_yeni_yazi("ekip ağacı", Dil.t("EKİP AĞACI"), 17)
	_yeni_yazi("ekip ağacı", dir_kat_ad, 12)
	var sat_ic: float = app._ekip._ic.size.y
	var en_alt := 0.0
	for k in app._ekip.satir_rect:
		en_alt = maxf(en_alt, (app._ekip.satir_rect[k] as Rect2).end.y)
	_kontrol("kaydırma yok: içerik kart içinde (en alt satır %.0f, arşiv %.0f <= %.0f), Kaydirici gerekli değil" % [en_alt, app._ekip.arsiv_r.end.y, sat_ic], en_alt <= sat_ic and app._ekip.arsiv_r.end.y <= sat_ic and not app._ekip.kay.gerekli())
	# düğüm yazıları (px / kontrast): her satırın adı
	var yazi_ok := true
	for s in sat:
		var ad := String(s["ad"])
		if String(s.get("kat", "")) != "":
			ad = "%s · %s" % [s["kat"], ad]
		var k := _yazi(ad, 12) if String(s["tur"]) == "mudur" else _yazi(ad, 11)
		if k.is_empty():
			yazi_ok = false
			print("  yazı yok: ", ad)
			continue
		min_px = mini(min_px, int(k["px"]))
		var kn := Yazi.oran(k["fg"], k["bg"])
		min_kontrast = minf(min_kontrast, kn)
		if int(k["px"]) < 11 or kn < 4.5:
			yazi_ok = false
			print("  düşük: ", ad, " ", k["px"], " ", kn)
	_kontrol("ağaç düğüm adları çizildi, px >= 11, kontrast >= 4,5", yazi_ok)
	await _kaydet("ekip")
	# düğüm tıklama -> detay -> geri -> ağaç
	var hedef_i := -1
	for i in sat.size():
		if String(sat[i]["tur"]) == "mudur" and String(sat[i]["mid"]) == bekleyen_serit:
			hedef_i = i
	_kontrol("ağaçta bekleyen şerit düğümü var (%s)" % bekleyen_serit, hedef_i >= 0)
	if hedef_i >= 0:
		var kimlik := "dugum:%s:%d" % [bekleyen_serit, hedef_i]
		await _tikla((app._ekip.satir_rect[kimlik] as Rect2).get_center() + app._ekip._ic.position)
		_kontrol("düğüme tık -> detay (%s, %s)" % [app.gorunum, app._mid], app.gorunum == "detay" and app._mid == bekleyen_serit)
		app.geri()
		await _gecis_bekle()
		_kontrol("detaydan geri -> Ekip ağacı, aynı kat (%s)" % app.gorunum, app.gorunum == "ekip" and app._ekip.kat_key == dir_kat)
	# arşiv listesi: en çok arşivli katta (TR: direktör katı; EN: Space Cat)
	var ark_key := dir_kat
	var ark_n := an
	for fl in d["floors"]:
		var nn: int = (Zincir.ozet(fl, Bekleme.simdi())["arsiv"] as Array).size()
		if nn > ark_n:
			ark_n = nn
			ark_key = String(fl["key"])
	_kontrol("arşivli kat bulundu (%s, %d)" % [ark_key, ark_n], ark_n > 0)
	if ark_key != dir_kat:
		app.ekip_agaci_ac(ark_key)
		await _gecis_bekle()
		_kontrol("başka kat için Ekip ağacı (%s)" % app._ekip.kat_key, app._ekip.kat_key == ark_key)
	an = ark_n
	await _topla([app._ekip, app._ekip._ic])
	if ark_key != dir_kat:   # K2 kesimi: aynı katta (dir_kat) bu satır yukarıda aynı ağaç durumunda kontrol edildi
		_yeni_yazi("ekip ağacı", Dil.t("arşiv · %d") % an, 12)
	await _tikla(app._ekip.arsiv_r.get_center() + app._ekip._ic.position)
	_kontrol("arşiv satırına tık -> düz arşiv listesi", app._ekip.arsiv_acik_mi())
	await _topla([app._ekip, app._ekip._ic])
	_kontrol("arşiv listesi %d satır (= N %d)" % [app._ekip.satir_rect.size(), an], app._ekip.satir_rect.size() == mini(an, EkipAgaci.ARSIV_MAX))
	_yeni_yazi("arşiv listesi", Dil.t("ARŞİV · %d") % an, 17)
	await _kaydet("ekip_arsiv")
	await _tikla(app._ekip.geri_ok_r.get_center() + app._ekip._ic.position)
	_kontrol("geri ok -> ağaç", not app._ekip.arsiv_acik_mi() and app.gorunum == "ekip")
	app.geri()
	await _gecis_bekle()
	_kontrol("Esc/geri -> plaza", app.gorunum == "plaza")

	# ============================================================ 4) açılışlar
	print("== açılışlar: düğme, sağ tık, tepsi")
	app._dugme_goster = 99.0
	app._ust.queue_redraw()
	var dugme: Dictionary = {}
	var puantaj_d: Dictionary = {}
	for dd in app._dugmeler():
		if String(dd["kod"]) == "ekip":
			dugme = dd
		if String(dd["kod"]) == "puantaj":
			puantaj_d = dd
	_kontrol("plaza 'Ekip' düğmesi var", not dugme.is_empty())
	if not dugme.is_empty():
		var dr: Rect2 = dugme["rect"]
		var pr: Rect2 = puantaj_d["rect"]
		_kontrol("Ekip düğmesi Puantaj'ın hemen yanında (%s / %s) ve ekran içinde" % [str(dr), str(pr)], absf(dr.position.x - pr.end.x) <= 6.0 and dr.position.x >= 0.0 and dr.end.x <= 420.0)
		await _topla([app._ust])
		_yeni_yazi("düğme", Dil.t("Ekip"), 13)
		await _kaydet("plaza_dugme")
		await _tikla(dr.get_center())
		_kontrol("Ekip düğmesine tık -> Ekip ağacı", app.gorunum == "ekip")
		app.geri()
		await _gecis_bekle()
	# tepsi
	app._tepsi._doldur()
	var tm: PopupMenu = app._tepsi.menu
	var ti := tm.get_item_index(6)
	_kontrol("tepsi: 'Ekip ağacı' öğesi (id 6) var: '%s'" % (tm.get_item_text(ti) if ti >= 0 else ""), ti >= 0 and tm.get_item_text(ti) == Dil.t("Ekip ağacı"))
	app._tepsi._calistir(6)
	await _gecis_bekle()
	_kontrol("tepsi 'Ekip ağacı' -> görünüm ekip", app.gorunum == "ekip")
	app.geri()
	await _gecis_bekle()
	# sağ tık: kişi
	var mr := Rect2()
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["mid"]) == isci_serit and String(e["kd"]["wid"]) == "":
				mr = e["rect"]
	_kontrol("plazada işçili şerit müdürü rect'i var", mr.size.x > 0.0)
	if mr.size.x > 0.0:
		app.fare_hareket(mr.get_center())
		app.menu_ac(mr.get_center())
		await _bekle(0.3)
		var adlar: Array = []
		var eylem := ""
		for o in app._menu_ogeler:
			adlar.append(o["ad"])
			if o["ad"] == Dil.t("Ekip ağacı"):
				eylem = String(o["eylem"])
		_kontrol("müdür sağ tık menüsünde 'Ekip ağacı' (%s)" % eylem, eylem.begins_with("ekip:") and eylem.length() > 5)
		await _topla([app._ust])
		_yeni_yazi("menü", Dil.t("Ekip ağacı"), -1)
		await _kaydet("menu_mudur")
		app._menu_acik = false
		app._menu_calistir(eylem)
		await _gecis_bekle()
		_kontrol("menü eylemi -> Ekip ağacı, müdürün katı (%s)" % app._ekip.kat_key, app.gorunum == "ekip" and app._ekip.kat_key == String(_kat_of(d, isci_serit)["key"]))
		app.geri()
		await _gecis_bekle()
	# sağ tık: kat
	var kp := Vector2(-1, -1)
	var y := 40.0
	while y < 640.0 and kp.x < 0.0:
		var x := 20.0
		while x < 400.0:
			var h: Dictionary = app._plaza.hedef_at(Vector2(x, y))
			if String(h.get("tip", "")) == "kat" and String(h.get("kat_key", "")) == dir_kat:
				kp = Vector2(x, y)
				break
			x += 6.0
		y += 6.0
	_kontrol("plazada direktör katı tıklanabilir (%s)" % str(kp), kp.x >= 0.0)
	if kp.x >= 0.0:
		app.menu_ac(kp)
		var e2 := ""
		for o in app._menu_ogeler:
			if o["ad"] == Dil.t("Ekip ağacı"):
				e2 = String(o["eylem"])
		_kontrol("kat sağ tık menüsünde 'Ekip ağacı' (%s)" % e2, e2 == "ekip:" + dir_kat)
		app._menu_acik = false

	# ============================================================ 5) şerit
	print("== şerit: yol + bekleyen")
	# bekleyen rütbesiz halka: ata zincirinde şerit olan bir müdür seç
	var d5 := taban.duplicate(true)
	var halka_mid := ""
	var halka_serit_ad := ""
	for fl in d5["floors"]:
		for m in fl["managers"]:
			if halka_mid == "" and String(m.get("rutbe", "")) == "" and String(m.get("ust", "")) != "":
				var ust_m := Dictionary()
				for fl2 in d5["floors"]:
					for m2 in fl2["managers"]:
						if String(m2.get("local_id", "")) == String(m["ust"]):
							ust_m = m2
				if String(ust_m.get("rutbe", "")) == "serit":
					halka_mid = String(m["id"])
					m["state"] = "waiting"
					m["bekleme_bas"] = simdi - 840.0
					m["last_active"] = simdi - 840.0
	_ver(d5)
	await _bekle(0.8)
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	_kontrol("şerit kuruldu", s != null)
	if s != null:
		var i_ser := s._idx_of(isci_serit)
		var i_dir := s._idx_of(dir_mid)
		_kontrol("şeritte işçili şerit (%d) ve direktör (%d) oturumları var" % [i_ser, i_dir], i_ser >= 0 and i_dir >= 0)
		var ser_m: Dictionary = app._mudur_bul(isci_serit)
		var onek := "★ → %s: " % String(ser_m["ad"]).replace(" · ", " ")
		s._odak_ata(s.isler[i_ser])
		s._sat2 = 0
		Yazi.kayit.clear()
		Yazi.kayit_acik = true
		await _bekle(0.8)
		Yazi.kayit_acik = false
		_kayit = Yazi.kayit.duplicate()
		var t1 := s.satir1_metni()
		_kontrol("şerit 1. satır yol: '%s' '%s...' ile başlar" % [t1, onek], t1.begins_with(onek) and bool(s.isler[i_ser].get("yol_yildiz", false)))
		# çizilen parçalar: şerit adı + ": " px / kontrast
		var seg := String(ser_m["ad"]).replace(" · ", " ")
		_yeni_yazi("şerit yolu", seg, 14)
		_yeni_yazi("şerit yolu", ": ", 14)
		if s.pencere != null:
			s.pencere.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/%s%sserit_yol.png" % [ON_EK, "en_" if en else ""]))
			print("kaydedildi: serit_yol")
		s._odak_ata(s.isler[i_dir])
		await _bekle(0.7)
		var td := s.satir1_metni()
		_kontrol("direktör 1. satırı yolsuz, eski biçim ('%s')" % td, td.begins_with("★ ") and td.find("→") < 0 and (s.isler[i_dir]["yol"] as Array).is_empty())
		if halka_mid != "":
			var i_h := s._idx_of(halka_mid)
			_kontrol("rütbesiz bekleyen halka şeritte (%d)" % i_h, i_h >= 0)
			if i_h >= 0:
				var hi: Dictionary = s.isler[i_h]
				var satirlar: Array = hi["satirlar"]
				var bek_s := ""
				for sr in satirlar:
					if String(sr["tur"]) == "bekliyor" and String(sr["m"]).find(Dil.t("Seni bekliyor")) >= 0:
						bek_s = String(sr["m"])
				var ust_ad := ""
				for fl in d5["floors"]:
					for m in fl["managers"]:
						if String(m.get("id", "")) == halka_mid:
							for fl2 in d5["floors"]:
								for m2 in fl2["managers"]:
									if String(m2.get("local_id", "")) == String(m["ust"]):
										ust_ad = String(app._mudur_bul(String(m2["id"]))["ad"]).replace(" · ", " ")
				_kontrol("bekleyen satırı '%s' şerit adı '%s' ile biter" % [bek_s, ust_ad], bek_s.ends_with(" · " + ust_ad) and bek_s.find("14") >= 0)
				_kontrol("rütbesiz halkada yol yok (1. satır eskisi gibi)", (hi["yol"] as Array).is_empty())
		# bekleyen şerit müdürü: ad zaten şerit adı (ek yok)
		var i_b := s._idx_of(bekleyen_serit)
		if i_b >= 0:
			var bm: Dictionary = app._mudur_bul(bekleyen_serit)
			var bs := ""
			for sr in (s.isler[i_b]["satirlar"] as Array):
				if String(sr["tur"]) == "bekliyor" and String(sr["m"]).find(Dil.t("Seni bekliyor")) >= 0:
					bs = String(sr["m"])
			_kontrol("bekleyen şerit satırı şerit adını içerir ('%s')" % bs, bs.ends_with(String(bm["ad"])))
		app.mod_uygula("plaza")
		await _bekle(1.2)
