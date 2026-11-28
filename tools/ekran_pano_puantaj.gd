extends SceneTree
## Overtime v8 testi (B): Puantaj panosu (açma/kapama yolları, sekmeler, CSV), kariyer kartı, yoğunluk görselleri (4 seviye × plaza/ofis/şerit),
## gece, konfeti, gun_sonu/rekor olayları, ayarlar menüsü, lejant, yeniden hesap, okunurluk. YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_pano_puantaj.gd -Zaman 300
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/ekran_pano_puantaj.gd -Zaman 300   (gerçek oturum verisi)
## Puantaj verisi iki modda da test fikstüründen gelir (tests/fixtures/puantaj/kok + sentetik günler); CSV geçici klasöre yazılır, gerçek Belgeler'e DEĞİL.
## Çıktı: shots/v8_*.png
const FIKSTUR := "res://tests/fixtures/puantaj/kok"
const TEST_KOK := "user://puantaj_v8_test/kok"
const TEST_VERI := "user://puantaj_v8_test/veri"
const TEST_AYAR := "user://puantaj_v8_test/yok_ayar.json"
const D2 := "2026-11-25"

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var pz: Puantaj
var tum := {}                    ## okunurluk: stil -> {m, px, fg, bg, nerede}
var _son_kayit: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 6) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/v8_%s.png" % ad)

func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _kaydet(ad: String) -> void:
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _btn(p: Vector2, basili: bool, dugme := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = dugme
	ev.pressed = basili
	ev.position = p
	return ev

func _tus(k: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	return ev

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

## Deterministik veri: örnek modda fikstür; gerçek modda canlı oturumlar (kat yoksa fikstür).
func _kaynak() -> Dictionary:
	if not ornek:
		var g: Dictionary = app._veri.duplicate(true)
		if (g.get("floors", []) as Array).size() > 0:
			return g
	return taban.duplicate(true)

## Detay testleri için: adlı işçisi olan bir oturum içeren veri (gerçek veride yoksa fikstür).
func _kaynak_isci() -> Dictionary:
	var d := _kaynak()
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["state"]) != "away":
				for w in m["workers"]:
					return d
	return taban.duplicate(true)

func _hepsi_bos(d: Dictionary) -> Dictionary:
	var b := d.duplicate(true)
	for f in b["floors"]:
		for m in f["managers"]:
			m["state"] = "idle"
			m["workers"] = []
	return b

func _ofis_veri() -> Dictionary:
	## ofiste tarayıcı (Pip) çalışsın ve her seviyede kalabalık bir kat görünsün: fikstürden
	var d := taban.duplicate(true)
	for f in d["floors"]:
		for m in f["managers"]:
			for w in m["workers"]:
				if String(w["type"]) == "tarayici":
					w["state"] = "working"
	return d

# ---------------------------------------------------------------- puantaj fikstürü
func _kopyala(kaynak: String, hedef: String) -> void:
	DirAccess.make_dir_recursive_absolute(hedef)
	var da := DirAccess.open(kaynak)
	for d in da.get_directories():
		_kopyala(kaynak + "/" + d, hedef + "/" + d)
	for f in da.get_files():
		var o := FileAccess.open(hedef + "/" + f, FileAccess.WRITE)
		o.store_buffer(FileAccess.get_file_as_bytes(kaynak + "/" + f))
		o.close()

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

func _yeni_puantaj() -> Puantaj:
	var p := Puantaj.new(TEST_KOK, TEST_VERI, TEST_AYAR)
	p.tz_sn = 0.0
	p.esik_sn = 600.0
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	p.okuyucu.sirketler = {"Alfa": ["alfa"]}
	p.okuyucu.ad_haritasi = {}
	return p

func _egri(tepeler: Array) -> Array:
	var e: Array = []
	for k in 96:
		var v := 0.0
		for t in tepeler:
			var d := (float(k) - float(t[0])) / float(t[2])
			v += float(t[1]) * exp(-d * d)
		e.append(snappedf(v, 0.01))
	return e

func _calisan(tur: String, sn: int, gorev: int, arac: int, araclar: Dictionary, sirketler: Dictionary, verilen := 0, adim := 0) -> Dictionary:
	return {"tur": tur, "sn": sn, "gorev": gorev, "arac": arac, "araclar": araclar, "sirketler": sirketler, "verilen_is": verilen, "adim": adim}

## Fikstür taraması + 7 günlük zengin sentetik veri (gerçek Puantaj yapısı; yalnız bellek ve test dizini).
func _puantaj_kur() -> void:
	_sil("user://puantaj_v8_test")
	_kopyala(FIKSTUR, TEST_KOK)
	DirAccess.make_dir_recursive_absolute(TEST_VERI)
	pz = _yeni_puantaj()
	pz.tara_senkron()
	_sentetik_gunler()

## 19–25 Kasım için zengin sentetik günler (fikstür taramasının hesapladığı günlerin üstüne yazılır).
func _sentetik_gunler() -> void:
	var ekip_sa := [4.2, 9.6, 7.1, 11.8, 5.5, 13.9, 12.4]   # 19..25 Kasım
	var sen_sa := [1.1, 1.9, 1.4, 2.2, 0.9, 2.4, 1.8]
	for i in 7:
		var tarih := pz.tarih_ekle(D2, i - 6)
		var g := pz._gun_iskelet(tarih)
		var e := int(ekip_sa[i] * 3600.0)
		var s := int(sen_sa[i] * 3600.0)
		g["ekip_sn"] = e
		g["sen_sn"] = s
		g["overtime_sn"] = maxi(0, e - s)
		g["yokken_sn"] = int(e * 0.78)
		g["gece_sn"] = int(e * 0.22)
		g["mesaj"] = 18 + i * 4
		g["gorev"] = {"isci": 9 + i * 3, "adim": 17 + i * 5, "tur": 6 + i}
		g["gorev_toplam"] = int(g["gorev"]["isci"]) + int(g["gorev"]["adim"])
		g["sirket_dagilim"] = {
			"Fluff Frenzy": {"ekip_sn": int(e * 0.46), "gorev": 22 + i * 4},
			"Overtime Studio": {"ekip_sn": int(e * 0.27), "gorev": 11 + i},
			"MarketSuite": {"ekip_sn": int(e * 0.17), "gorev": 6 + i},
			"Uğrak": {"ekip_sn": int(e * 0.10), "gorev": 2 + i},
		}
		g["calisan"] = {
			"Max": _calisan("isci", int(e * 0.24), 14 + i, 220 + i * 17, {"Edit": 120 + i * 9, "Bash": 70, "Read": 30}, {"Fluff Frenzy": int(e * 0.14), "Overtime Studio": int(e * 0.10)}),
			"Ada": _calisan("isci", int(e * 0.19), 8 + i, 160, {"Bash": 90, "Edit": 50, "Grep": 20}, {"Fluff Frenzy": int(e * 0.19)}),
			"Iris": _calisan("isci", int(e * 0.12), 5 + i, 90, {"mcp__blender__execute_blender_code": 60, "Bash": 30}, {"Fluff Frenzy": int(e * 0.12)}),
			"Otto": _calisan("isci", int(e * 0.10), 7, 75, {"Bash": 70, "Read": 5}, {"MarketSuite": int(e * 0.10)}),
			"Pip": _calisan("isci", int(e * 0.06), 11, 55, {"Grep": 30, "Read": 25}, {"Overtime Studio": int(e * 0.06)}),
			"Geronimo": _calisan("mudur", int(e * 0.21), 0, 140, {"Bash": 60, "Edit": 50, "Read": 30}, {"Fluff Frenzy": int(e * 0.21)}, 14 + i, 17 + i),
			"Morgan": _calisan("mudur", int(e * 0.08), 0, 40, {"Read": 25, "Edit": 15}, {"MarketSuite": int(e * 0.08)}, 4, 6),
		}
		g["yogunluk_egri"] = _egri([[10.0, 3.0 + i * 0.2, 4.0], [44.0, 2.2, 5.0], [60.0, 1.8, 4.0], [82.0, 1.0, 5.0]])
		g["rekor_eszaman"] = 3 + (i % 4)
		g["en_yogun_saat"] = Puantaj.en_yogun_saat(g["yogunluk_egri"])
		g["token"] = Puantaj.ornek_token_gun(i, "en" if Dil.en_mi() else "tr")   # v10.3: örnek token defteri
		pz._kilit.lock()
		pz._gunler[tarih] = g
		pz._kilit.unlock()

# ---------------------------------------------------------------- başlangıç
func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")   # v9d: varsayilan kapali; bu test kesit gorunumunu varsayar
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(2.0)
	var ay := _ayar_oku()
	for k in ["isimler", "bosverilen", "mudur_sira", "mudur_sira_son", "havuz_atama"]:
		ay.erase(k)
	ay["mod"] = "plaza"
	_ayar_yaz(ay)
	DirAccess.remove_absolute(Isimler.durum_yolu_of(app._ayar_yol))   # v10.4: ad durumu ayrı dosyada
	Isimler.yukle(app._ayar_yol)
	app.bosverilen = {}
	app._olaylar.dogrulama_sn = 0.0
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false, "gun_sonu": true, "rekor": false}
	_puantaj_kur()
	app.puantaj = pz
	app._yeniden_hesap_bekle = false
	app._ekip_onb_t = -100.0
	app._ayin_onb_t = -100.0
	var d0 := _kaynak()
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(d0)
	await _bekle(0.8)
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " puantaj hazir=", pz.hazir_mi, " gun=", pz.gunler_listesi().size())
	await _hepsi()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	pz.kapat()
	_sil("user://puantaj_v8_test")
	var tmp: String = app.csv_klasoru()
	if DirAccess.dir_exists_absolute(tmp):
		_sil(tmp)
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

func _ayar_oku() -> Dictionary:
	if not FileAccess.file_exists(app._ayar_yol):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(app._ayar_yol))
	return d if d is Dictionary else {}

func _ayar_yaz(d: Dictionary) -> void:
	var f := FileAccess.open(app._ayar_yol, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

func _hepsi() -> void:
	await _bolum_dugmeler()
	await _bolum_pano_ac_kapa()
	await _bolum_sekmeler()
	await _bolum_csv()
	await _bolum_kariyer()
	await _bolum_hesaplaniyor()
	await _bolum_plaza_yogunluk()
	await _bolum_ofis_yogunluk()
	await _bolum_gece_konfeti()
	await _bolum_olaylar()
	await _bolum_ayarlar()
	await _bolum_lejant()
	await _bolum_yeniden_hesap()
	await _bolum_serit()
	_bolum_okunurluk_ozet()

# ---------------------------------------------------------------- yardımcılar
func _plazaya() -> void:
	if app.mod != "plaza":
		app.mod_uygula("plaza")
		await _bekle(1.0)
	var n := 0
	while app.gorunum != "plaza" and n < 4:
		app.esc()
		await _bekle(0.45)
		n += 1
	app._lejant_acik = false
	app._menu_acik = false
	app.fare_hareket(Vector2(-50, -50))   # düğmeler gizlensin (ekran görüntüleri temiz)

## Her yeniden çizimi zorla, yazı kaydını topla (okunurluk) ve son kaydı sakla (metin aramaları için).
func _topla(ad: String) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	if app._ust != null:
		app._ust.queue_redraw()
	if app._plaza != null and app._plaza._ovr:
		app._plaza._ovr.queue_redraw()
	if app._ofis != null and app._ofis._ovr:
		app._ofis._ovr.queue_redraw()
		app._ofis._liste.queue_redraw()
	for kg in [app._detay, app._pano, app._kariyer]:
		if kg != null:
			kg.queue_redraw()
			if kg._ic:
				kg._ic.queue_redraw()
	if app._serit != null:
		app._serit._yenile()
	if app._bildirim != null and app._bildirim.kart != null and is_instance_valid(app._bildirim.kart):
		app._bildirim.kart.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	_son_kayit = Yazi.kayit.duplicate()
	for k in _son_kayit:
		var key := "%d|%s|%s" % [k["px"], (k["fg"] as Color).to_html(false), (k["bg"] as Color).to_html(false)]
		if not tum.has(key):
			tum[key] = {"m": k["m"], "px": k["px"], "fg": k["fg"], "bg": k["bg"], "nerede": [ad]}
		elif ad not in tum[key]["nerede"]:
			tum[key]["nerede"].append(ad)

func _yazi_var(onek: String) -> bool:
	for k in _son_kayit:
		if String(k["m"]).begins_with(onek):
			return true
	return false

func _yazi_icerir(parca: String) -> bool:
	for k in _son_kayit:
		if String(k["m"]).find(parca) >= 0:
			return true
	return false

func _pano_hedef(tip: String, ad := "") -> Dictionary:
	## Kaydırarak hedefi görünür yap; {} dönerse bulunamadı.
	app._pano.kay.ofs = 0.0
	for adim in 14:
		app._pano._ic.queue_redraw()
		await _kare(3)
		var ic := Rect2(app._pano._ic.position, app._pano._ic.size)
		for h in app._pano._hedefler:
			if String(h["tip"]) == tip and (ad == "" or String(h.get("ad", "")) == ad):
				var r: Rect2 = h["r"]
				if ic.encloses(r.grow(-1.0)):
					return h
		if not app._pano.kay.gerekli() or app._pano.kay.ofs >= app._pano.kay.maks() - 0.5:
			break
		app._pano.kay.ofs = app._pano.kay.ofs + 90.0
	return {}

# ---------------------------------------------------------------- 1) düğme dizilimi
func _bolum_dugmeler() -> void:
	print("== dugmeler")
	await _plazaya()
	app.fare_hareket(Vector2(200, 300))
	var liste: Array = app._dugmeler()
	var kodlar: Array = []
	var tasma := false
	var ust_uste := false
	for i in liste.size():
		kodlar.append(String(liste[i]["kod"]))
		var r: Rect2 = liste[i]["rect"]
		if r.position.x < 0.0 or r.end.x > 420.0:
			tasma = true
		for j in i:
			if r.intersects(liste[j]["rect"]):
				ust_uste = true
	_not("plaza düğmeleri", kodlar)
	_kontrol("B1 düğme: Şerit · Bildirim · Puantaj · Ekip · Sabitle · küçült · kapat sırası", kodlar == ["serit", "bildirim", "puantaj", "ekip", "pin", "min", "x"])   # v10.2b: Ekip eklendi
	_kontrol("B1 düğme: 7 düğme pencere içinde ve çakışmıyor", not tasma and not ust_uste)
	app.fare_hareket(Vector2(10, 10))
	var pr := Rect2()
	for d in liste:
		if String(d["kod"]) == "puantaj":
			pr = d["rect"]
	app.fare_hareket(pr.get_center())
	await _topla("plaza düğme hover")
	_kontrol("B1 düğme: Puantaj ipucu plakası çiziliyor (Mesai Defteri açıklaması)", _yazi_icerir("Mesai Defteri"))
	await _kaydet("plaza_dugmeler")

# ---------------------------------------------------------------- 2) pano açma / kapama
func _pano_dugmeyle_ac() -> void:
	app.fare_hareket(Vector2(200, 300))
	for d in app._dugmeler():
		if String(d["kod"]) == "puantaj":
			app.fare_tikla((d["rect"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)

func _menu_ogesi(eylem: String) -> Rect2:
	for o in app._menu_ogeler:
		if String(o["eylem"]) == eylem:
			return o["rect"]
	return Rect2()

func _bolum_pano_ac_kapa() -> void:
	print("== pano ac/kapa")
	await _plazaya()
	# --- açma 1: etiketli düğme
	_pano_dugmeyle_ac()
	await _bekle(0.55)
	_kontrol("B1 aç: düğme -> pano", app.gorunum == "puantaj" and app._pano.visible and app._plaza.visible)
	# --- kapama 1: ← düğmesi
	app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B1 kapa: ← düğmesi -> plaza", app.gorunum == "plaza" and not app._pano.visible)
	# --- açma 2: sağ tık menüsü
	app.menu_ac(Vector2(200, 300))
	var mr := _menu_ogesi("puantaj")
	_kontrol("B1 aç: sağ tık menüsünde 'Puantaj (Mesai Defteri)' var", mr.size.x > 0.0)
	app.fare_tikla(mr.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B1 aç: sağ tık menüsü -> pano", app.gorunum == "puantaj")
	# --- kapama 2: Esc
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.55)
	_kontrol("B1 kapa: Esc -> plaza", app.gorunum == "plaza")
	# --- açma 3: lobi tabelası
	await _topla("plaza lobi")
	var tr: Rect2 = app._plaza._puantaj_r
	_kontrol("B1 aç: lobide 'Puantaj ›' tabelası çiziliyor (%dx%d)" % [int(tr.size.x), int(tr.size.y)], tr.size.x > 20.0 and Rect2(0, 0, 420, 660).encloses(tr))
	var hh: Dictionary = app._plaza.hedef_at(tr.get_center())
	_kontrol("B1 aç: lobi tabelası hedef_at -> 'puantaj'", String(hh.get("tip", "")) == "puantaj")
	app.fare_tikla(tr.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B1 aç: lobi tabelası -> pano", app.gorunum == "puantaj")
	# --- kapama 3: sağ tık -> Geri
	app.fare_tikla(Vector2(200, 300), MOUSE_BUTTON_RIGHT)
	var gr := _menu_ogesi("geri")
	_kontrol("B1 kapa: pano sağ tık menüsünde 'Geri' var", gr.size.x > 0.0)
	_kontrol("B1 kapa: pano menüsünde ikinci 'Puantaj' öğesi yok", _menu_ogesi("puantaj").size.x == 0.0)
	app.fare_tikla(gr.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B1 kapa: sağ tık -> Geri -> plaza", app.gorunum == "plaza")
	# --- açma 4: tepsi menü öğesi
	app._tepsi._doldur()
	var idx: int = app._tepsi.menu.get_item_index(5)
	_kontrol("B1 aç: tepsi menüsünde Puantaj öğesi (id 5) var", idx >= 0 and String(app._tepsi.menu.get_item_text(idx)).begins_with("Puantaj"))
	app._tepsi._calistir(5)
	await _bekle(0.55)
	_kontrol("B1 aç: tepsi menü öğesi çağrısı -> pano", app.gorunum == "puantaj")
	# --- başlık plakası / sekme görünümü
	await _topla("pano bugun")
	_kontrol("B1 pano: büyük satır 'Ekip bugün ≈… mesai yaptı'", _yazi_var("Ekip bugün ≈") and _yazi_icerir("mesai yaptı"))
	_kontrol("B1 pano: 'Sen ≈… · overtime ≈…' ve 'Sen yokken ≈… · gece ≈…' satırları", _yazi_var("Sen ≈") and _yazi_var("Sen yokken ≈"))
	var oz: Dictionary = app._pano._d.get("oz", {})
	_kontrol("B1 pano: bugünkü ekip %.1f sa = puantaj verisi (%s)" % [float(oz.get("ekip_sn", 0)) / 3600.0, Olaylar.saat_metni(float(oz.get("ekip_sn", 0)))], int(oz.get("ekip_sn", -1)) == int(pz.bugun()["ekip_sn"]) and int(oz.get("ekip_sn", 0)) == int(12.4 * 3600.0))
	await _kaydet("pano_bugun")
	_kontrol("B1 pano: görünümde süre biçimi ≈ (13,9 sa / dk)", _yazi_icerir("≈12,4 sa"))
	_kontrol("B1 pano: Şirket / çalışan / ayın çalışanı / yoğunluk başlıkları", _yazi_var("ŞİRKETLER") and _yazi_var("ÇALIŞANLAR") and _yazi_var("AYIN ÇALIŞANI") and _yazi_var("BUGÜNKÜ YOĞUNLUK"))
	# kaydırılmış görüntüler (alt bölümler)
	app._pano.kay.ofs = 250.0
	await _topla("pano bugun alt 1")
	await _kaydet("pano_bugun_alt1")
	_kontrol("B1 pano: kaydırınca şirket dağılımı ve çalışan sıralaması", _yazi_var("ŞİRKETLER") or _yazi_var("ÇALIŞANLAR"))
	app._pano.kay.ofs = app._pano.kay.maks()
	await _topla("pano bugun alt 2")
	await _kaydet("pano_bugun_alt2")
	_kontrol("B1 pano: en altta ayın çalışanı, en yoğun saat, CSV düğmesi", _yazi_var("CSV olarak kaydet") and _yazi_var("en yoğun saat:"))
	_kontrol("B1 pano: kaydırma çubuğu var (içerik %.0f > görünen %.0f)" % [app._pano.kay.icerik, app._pano.kay.gorunur], app._pano.kay.gerekli())
	app.esc()
	await _bekle(0.55)
	_kontrol("B1 pano kapandı", app.gorunum == "plaza")

# ---------------------------------------------------------------- 3) sekmeler
func _bolum_sekmeler() -> void:
	print("== sekmeler")
	await _plazaya()
	app.puantaj_ac()
	await _bekle(0.55)
	var bekle_ekip := [pz.bugun(), pz.hafta(), pz.ay()]
	var adlar := ["bugun", "hafta", "ay"]
	var metinler := ["Ekip bugün ≈", "Ekip bu hafta ≈", "Ekip bu ay ≈"]
	for i in 3:
		var r: Rect2 = PuantajPano.SEKME_R[i]
		app.fare_tikla(r.get_center(), MOUSE_BUTTON_LEFT)
		await _bekle(0.3)
		await _topla("pano sekme " + adlar[i])
		var oz: Dictionary = app._pano._d["oz"]
		_kontrol("B1 sekme %s: seçildi, veri = Puantaj.%s (ekip %d sn)" % [adlar[i], adlar[i], int(oz["ekip_sn"])], app._pano.sekme == i and int(oz["ekip_sn"]) == int((bekle_ekip[i] as Dictionary)["ekip_sn"]))
		if i > 0:   # K2 kesimi: bugün sekmesinin büyük satırı yukarıda 'B1 pano: büyük satır' ile kontrol edildi
			_kontrol("B1 sekme %s: büyük satır '%s…'" % [adlar[i], metinler[i]], _yazi_var(metinler[i]))
		if i > 0:
			await _kaydet("pano_" + adlar[i])
	_kontrol("B1 sekme: hafta ≥ bugün, ay ≥ hafta (ekip sn)", int(bekle_ekip[1]["ekip_sn"]) >= int(bekle_ekip[0]["ekip_sn"]) and int(bekle_ekip[2]["ekip_sn"]) >= int(bekle_ekip[1]["ekip_sn"]))
	_kontrol("B1 sekme: hafta Pzt–bugün (3 gün), ay 1–25 Kasım (25 gün)", (bekle_ekip[1]["gunler"] as Array).size() == 3 and (bekle_ekip[2]["gunler"] as Array).size() == 25)
	# bugüne dön
	app.fare_tikla((PuantajPano.SEKME_R[0] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.3)
	_kontrol("B1 sekme: Bugün'e dönüldü", app._pano.sekme == 0)
	# 7 günlük grafik ve görevler verisi
	var son7 := pz.son7()
	_kontrol("B1 grafik: 7 gün (eskiden yeniye, bugün sonda)", son7.size() == 7 and String(son7[6]["tarih"]) == D2 and String(son7[0]["tarih"]) == "2026-11-19")
	_kontrol("B1 grafik: gün adları (Çar = bugün)", PuantajPano.gun_adi(D2) == "Çar" and PuantajPano.gun_adi("2026-11-23") == "Pts")

# ---------------------------------------------------------------- 4) CSV
func _bolum_csv() -> void:
	print("== csv")
	await _plazaya()
	app.puantaj_ac()
	await _bekle(0.55)
	var h := await _pano_hedef("csv")
	_kontrol("B1 CSV: 'CSV olarak kaydet' düğmesi görünür alanda", not h.is_empty())
	var klasor: String = app.csv_klasoru()
	var yol: String = app.csv_yolu(pz.bugun_anahtar())
	_kontrol("B1 CSV: test modunda yol geçici klasörde (%s), Belgeler'de değil" % klasor, klasor.find("overtime_csv_test") >= 0 and klasor.find("Belgeler") < 0 and klasor.find("Documents") < 0)
	_kontrol("B1 CSV: normal modda yol Belgeler/Overtime/puantaj_YYYY-MM-DD.csv biçimi", PuantajPano.kisa_yol("C:/Users/x/Documents/Overtime/puantaj_2026-11-25.csv") == "Belgeler/Overtime/puantaj_2026-11-25.csv")
	if FileAccess.file_exists(yol):
		DirAccess.remove_absolute(yol)
	var onceki_pencere: int = root.get_child_count()
	app.fare_tikla((h["r"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.4)
	_kontrol("B1 CSV: dosya yazıldı (%s)" % yol.get_file(), FileAccess.file_exists(yol))
	var satirlar := FileAccess.get_file_as_string(yol).split("\n", false) if FileAccess.file_exists(yol) else PackedStringArray()
	_kontrol("B1 CSV: başlık + günlük satırlar (%d satır, %d gün)" % [satirlar.size(), pz.gunler_listesi().size()], satirlar.size() == pz.gunler_listesi().size() + 1 and String(satirlar[0]).contains("Tarih;Sen (dk);Ekip (dk)"))
	_kontrol("B1 CSV: dialog açılmadı (yeni FileDialog/pencere yok)", root.get_child_count() == onceki_pencere)
	_kontrol("B1 CSV: yol plakada gösteriliyor ('Kaydedildi: …/puantaj_%s.csv')" % D2, String(app._pano.csv_mesaj).begins_with("Kaydedildi: ") and String(app._pano.csv_mesaj).ends_with("puantaj_%s.csv" % D2))
	await _topla("pano csv")
	_kontrol("B1 CSV: plaka metni çizildi", _yazi_var("Kaydedildi:") or _yazi_icerir("puantaj_"))
	await _kaydet("pano_csv")
	app.esc()
	await _bekle(0.55)

# ---------------------------------------------------------------- 5) kariyer kartı
func _bolum_kariyer() -> void:
	print("== kariyer")
	await _plazaya()
	app.puantaj_ac()
	await _bekle(0.55)
	var h := await _pano_hedef("calisan", "Max")
	_kontrol("B2 kariyer: puantaj panosunda 'Max' satırı var", not h.is_empty())
	app.fare_tikla((h["r"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B2 kariyer: çalışan satırı -> kariyer kartı (Max)", app.gorunum == "kariyer" and app._kariyer.visible and app._kariyer.ad == "Max")
	await _topla("kariyer max")
	var k: Dictionary = app._kariyer._k
	_kontrol("B2 kariyer: veri bulundu (toplam görev %d, süre %d sn, unvan '%s')" % [int(k["gorev"]["toplam"]), int(k["sn_toplam"]), String(k["unvan"])], bool(k["bulundu"]) and int(k["gorev"]["toplam"]) > 0 and String(k["unvan"]) != "")
	_kontrol("B2 kariyer: ad, rol ve unvan çiziliyor", _yazi_var("Max") and _yazi_var("Geliştirici") and _yazi_var(String(k["unvan"])))
	_kontrol("B2 kariyer: toplam / hafta / bugün + süre / ortalama / araç sayıları", _yazi_var("toplam görev") and _yazi_var("bu hafta") and _yazi_var("ortalama görev") and _yazi_var("araç çağrısı"))
	_kontrol("B2 kariyer: şirketler, son 5 görev, en sevdiği araç", _yazi_var("EN ÇOK ÇALIŞTIĞI ŞİRKETLER") and _yazi_var("SON 5 GÖREV") and _yazi_var("EN SEVDİĞİ ARAÇ"))
	await _kaydet("kariyer")
	app._kariyer.kay.ofs = app._kariyer.kay.maks()
	await _topla("kariyer max alt")
	_kontrol("B2 kariyer: süreler '≈' ile yazılı", _yazi_icerir("≈"))
	await _kaydet("kariyer_alt")
	# kapama: Esc -> pano, ← -> pano -> plaza
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.55)
	_kontrol("B2 kariyer: Esc -> panoya döner", app.gorunum == "puantaj")
	var h2 := await _pano_hedef("calisan", "Geronimo")
	_kontrol("B2 kariyer: müdür satırı (Geronimo) var", not h2.is_empty())
	app.fare_tikla((h2["r"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B2 kariyer: müdür kartı açıldı, işçiye verilen iş çiziliyor", app.gorunum == "kariyer" and app._kariyer.tur == "mudur")
	await _topla("kariyer mudur")
	_kontrol("B2 kariyer: müdür satırı 'işçiye iş verdi · … plan adımı bitirdi'", _yazi_icerir("işçiye iş verdi"))
	await _kaydet("kariyer_mudur")
	app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B2 kariyer: ← düğmesi -> panoya döner", app.gorunum == "puantaj")
	app.esc()
	await _bekle(0.55)
	_kontrol("B2 kariyer: pano Esc -> plaza", app.gorunum == "plaza")
	# detaydan: işçi satırı, müdür başlığı bağlantısı, sağ tık -> Kariyer
	var veri := _kaynak_isci()
	_ver(veri)
	await _bekle(0.5)
	var mid := ""
	var kat_key := ""
	for f in app._veri["floors"]:
		for m in f["managers"]:
			var adli := false
			for w in m["workers"]:
				if String(w.get("ad", "")) != "":
					adli = true
			if mid == "" and adli and String(m["state"]) != "away":
				mid = String(m["id"])
				kat_key = String(f["key"])
	_kontrol("B2 detay: işçisi olan bir müdür var", mid != "")
	if mid == "":
		return
	app.kat_ac(kat_key)
	await _bekle(0.6)
	app.detay_ac(mid)
	await _bekle(0.6)
	await _topla("detay kariyer baglantilari")
	var isci_h: Dictionary = {}
	var link_h: Dictionary = {}
	for hd in app._detay._hedefler:
		if String(hd["tip"]) == "isci" and isci_h.is_empty():
			isci_h = hd
		if String(hd["tip"]) == "kariyer_link":
			link_h = hd
	_kontrol("B2 detay: işçi satırları tıklanır, müdür başlığında 'Kariyer ›' bağlantısı var", not isci_h.is_empty() and not link_h.is_empty())
	_kontrol("B2 detay: 'Kariyer ›' plakası çiziliyor", _yazi_var("Kariyer ›"))
	await _kaydet("detay_kariyer_link")
	if not isci_h.is_empty():
		var gorunur := Rect2(app._detay._ic.position, app._detay._ic.size).encloses((isci_h["r"] as Rect2).grow(-1.0))
		if not gorunur:
			app._detay.scroll = 99.0
			await _topla("detay kaydirilmis")
			for hd in app._detay._hedefler:
				if String(hd["tip"]) == "isci":
					isci_h = hd
					break
		var ad_i := String(isci_h["ad"])
		var cp: Vector2 = (isci_h["r"] as Rect2).get_center()
		cp.y = clampf(cp.y, app._detay._ic.position.y + 4.0, app._detay._ic.position.y + app._detay._ic.size.y - 4.0)
		app.fare_tikla(cp, MOUSE_BUTTON_LEFT)
		await _bekle(0.55)
		_kontrol("B2 detay: işçi satırı -> kariyer kartı (%s)" % ad_i, app.gorunum == "kariyer" and app._kariyer.ad == ad_i and app._kariyer_kaynak == "detay")
		app._input(_tus(KEY_ESCAPE))
		await _bekle(0.55)
		_kontrol("B2 detay: kariyer Esc -> detaya döner", app.gorunum == "detay")
	app._detay.scroll = 0.0
	await _topla("detay basa")
	for hd in app._detay._hedefler:
		if String(hd["tip"]) == "kariyer_link":
			link_h = hd
	app.fare_tikla((link_h["r"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B2 detay: 'Kariyer ›' bağlantısı -> müdür kariyer kartı", app.gorunum == "kariyer" and app._kariyer.tur == "mudur")
	app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.55)
	_kontrol("B2 detay: kariyer ← -> detaya döner", app.gorunum == "detay")
	# sağ tık -> Kariyer (işçi satırı üstünde)
	# v9.5b: başlık uzadı (arka plan + bağlam satırı); işçi satırı görünsün diye en alta kaydır
	app._detay.kay.ofs = app._detay.kay.maks()
	app._detay._ic.queue_redraw()
	await _bekle(0.3)
	var wh := {}
	var gorunur_ic := Rect2(app._detay._ic.position, app._detay._ic.size)
	for hd in app._detay._hedefler:
		if String(hd["tip"]) == "isci" and gorunur_ic.encloses(hd["r"]):
			wh = hd
			break
	if not wh.is_empty():
		var wp: Vector2 = (wh["r"] as Rect2).get_center()
		wp.y = clampf(wp.y, app._detay._ic.position.y + 4.0, app._detay._ic.position.y + app._detay._ic.size.y - 4.0)
		app.fare_tikla(wp, MOUSE_BUTTON_RIGHT)
		var kr := Rect2()
		for o in app._menu_ogeler:
			if String(o["eylem"]).begins_with("kariyer:isci:"):
				kr = o["rect"]
		_kontrol("B2 detay: işçiye sağ tık menüsünde 'Kariyer' var", kr.size.x > 0.0)
		if kr.size.x > 0.0:
			app.fare_tikla(kr.get_center(), MOUSE_BUTTON_LEFT)
			await _bekle(0.55)
			_kontrol("B2 detay: sağ tık -> Kariyer -> kart açıldı", app.gorunum == "kariyer")
			app.esc()
			await _bekle(0.55)
	await _plazaya()

# ---------------------------------------------------------------- 6) hesaplanıyor
func _bolum_hesaplaniyor() -> void:
	print("== hesaplaniyor")
	await _plazaya()
	var gercek: Puantaj = app.puantaj
	var yarim := Puantaj.new(TEST_KOK, "user://puantaj_v8_test/veri_yarim", TEST_AYAR)
	yarim.ilerleme = 0.42
	app.puantaj = yarim
	app.puantaj_ac()
	await _bekle(0.6)
	await _topla("pano hesaplaniyor")
	_kontrol("B1 pano: ilk tarama sürerken 'Puantaj hesaplanıyor… %42'", _yazi_var("Puantaj hesaplanıyor… %42"))
	await _kaydet("pano_hesaplaniyor")
	app.esc()
	await _bekle(0.55)
	app.puantaj = null
	app.puantaj_ac()
	await _bekle(0.6)
	await _topla("pano kapali")
	_kontrol("B1 pano: Puantaj yoksa 'Puantaj şu an kapalı.'", _yazi_var("Puantaj şu an kapalı."))
	app.esc()
	await _bekle(0.55)
	app.puantaj = gercek
	app._ekip_onb_t = -100.0
	app._ayin_onb_t = -100.0

# ---------------------------------------------------------------- 7) plaza yoğunluk
func _bolum_plaza_yogunluk() -> void:
	print("== plaza yogunluk")
	await _plazaya()
	var veri := _kaynak()
	_ver(veri)
	await _bekle(0.6)
	var sevs := ["sakin", "normal", "yogun", "haldir"]
	for sv in sevs:
		app.yogunluk_zorla(sv, false, 5)
		await _bekle(0.9)
		await _topla("plaza " + sv)
		_kontrol("B3 plaza %s: seviye uygulandı (plaza.seviye=%s)" % [sv, app._plaza.seviye], app._plaza.seviye == sv and app.yogunluk_seviye() == sv)
		if sv == "haldir":
			await _kaydet_faz("plaza_haldir")
		else:
			await _kaydet("plaza_" + sv)
	# sakin: pencereler loş (3B yeniden kurulur), haldır: BUSY! neonu + led
	app.yogunluk_zorla("haldir", false, 5)
	await _bekle(0.8)
	await _topla("plaza haldir busy")
	var gorunen_acik := 0
	var gorunen_kapali := 0
	for i in 10:
		await _bekle(0.2)
		await _topla_hizli()
		if _yazi_var("BUSY!"):
			gorunen_acik += 1
		else:
			gorunen_kapali += 1
	_kontrol("B3 plaza haldır huldur: neon yanıp sönüyor (açık %d, kapalı %d kare)" % [gorunen_acik, gorunen_kapali], gorunen_acik > 0 and gorunen_kapali > 0)
	# ≤ 5 fps: 2 sn'de ilerle() çağrısı sayısı
	var n0: int = app._plaza._n
	await _bekle(2.0)
	var dn: int = app._plaza._n - n0
	_kontrol("B3 plaza: süs animasyonu ≤ 5 fps (2 sn'de %d kare)" % dn, dn <= 11)
	app.yogunluk_zorla("yogun", false, 3)
	await _bekle(0.6)
	app.yogunluk_zorla("normal", false, 2)
	await _bekle(0.4)
	var p_ayin: String = String(pz.ayin_calisani().get("ad", ""))
	await _topla("plaza lobi ayin")
	_kontrol("B3 plaza: lobide 'Ayın çalışanı: %s' plakası" % p_ayin, p_ayin != "" and _yazi_var("Ayın çalışanı: " + p_ayin))
	_kontrol("B3 plaza: lobi plakaları pencere içinde", Rect2(0, 0, 420, 660).encloses(app._plaza._puantaj_r))
	app.yogunluk_zorla("", false, -1)

## Haldır huldur: BUSY! neonunun yanık olduğu karede (5 fps fazı) görüntü al.
func _kaydet_faz(ad: String) -> void:
	for i in 40:
		if (app._plaza._tick / 2) % 2 == 0:
			break
		await _bekle(0.05)
	app._plaza._ovr.queue_redraw()
	await _kare(2)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _topla_hizli() -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app._plaza._ovr.queue_redraw()
	await _kare(3)
	Yazi.kayit_acik = false
	_son_kayit = Yazi.kayit.duplicate()

# ---------------------------------------------------------------- 8) ofis yoğunluk
func _bolum_ofis_yogunluk() -> void:
	print("== ofis yogunluk")
	await _plazaya()
	var veri := _ofis_veri()
	_ver(veri)
	await _bekle(0.5)
	var kat_key := String(veri["floors"][0]["key"])
	app.yogunluk_zorla("normal", false, 5)
	app.kat_ac(kat_key)
	await _bekle(0.7)
	for sv in ["sakin", "normal", "yogun", "haldir"]:
		app.yogunluk_zorla(sv, false, 5)
		await _bekle(0.9)
		await _topla("ofis " + sv)
		_kontrol("B3 ofis %s: seviye uygulandı (ofis.seviye=%s)" % [sv, app._ofis.seviye], app._ofis.seviye == sv)
		if sv != "normal":
			var et := {"sakin": "ofis sakin", "yogun": "ofis yoğun", "haldir": "haldır huldur"}[sv] as String
			_kontrol("B3 ofis %s: seviye etiketi '%s' çiziliyor" % [sv, et], _yazi_var(et))
		await _kaydet("ofis_" + sv)
	# haldır huldur: Pip koşar (konum değişir), müdür ayakta
	var kosan: Node3D = null
	for s in app._ofis._ist:
		if bool(s.get("kos", false)):
			kosan = s["k"]
	_kontrol("B3 ofis haldır huldur: Pip (tarayıcı) koşan olarak işaretli", kosan != null)
	if kosan != null:
		var p0 := kosan.position
		await _bekle(0.6)
		var p1 := kosan.position
		_kontrol("B3 ofis haldır huldur: Pip masalar arasında koşuyor (konum %.2f -> %.2f)" % [p0.x, p1.x], absf(p1.x - p0.x) > 0.05)
	var ayakta := false
	for e in app._ofis._kisiler:
		if String(e["poz"]) == "ayakta" and String(e["wid"]) == "":
			ayakta = true
	_kontrol("B3 ofis haldır huldur: müdür ayakta", ayakta)
	var n0: int = app._ofis._n
	await _bekle(2.0)
	var dn: int = app._ofis._n - n0
	_kontrol("B3 ofis: süs animasyonu ≤ 5 fps (2 sn'de %d kare)" % dn, dn <= 11)
	# yoğun: masada kupa (MeshInstance sayısı normal'e göre artar)
	app.yogunluk_zorla("normal", false, 5)
	await _bekle(0.6)
	var mesh_normal := _mesh_say(app._ofis.kok)
	app.yogunluk_zorla("yogun", false, 5)
	await _bekle(0.6)
	var mesh_yogun := _mesh_say(app._ofis.kok)
	app.yogunluk_zorla("haldir", false, 5)
	await _bekle(0.6)
	var mesh_haldir := _mesh_say(app._ofis.kok)
	_kontrol("B3 ofis: masada kupa birikir (parça normal %d < yoğun %d < haldır huldur %d)" % [mesh_normal, mesh_yogun, mesh_haldir], mesh_yogun > mesh_normal and mesh_haldir > mesh_yogun)
	app.yogunluk_zorla("", false, -1)
	await _bekle(0.5)
	app.geri()
	await _bekle(0.55)

func _mesh_say(n: Node) -> int:
	var t := 1 if n is MeshInstance3D else 0
	for c in n.get_children():
		t += _mesh_say(c)
	return t

# ---------------------------------------------------------------- 9) gece + konfeti
func _bolum_gece_konfeti() -> void:
	print("== gece / konfeti")
	await _plazaya()
	_ver(_kaynak())
	app.saat_degistir(23.5)
	app.yogunluk_zorla("yogun", true, 3)
	await _bekle(1.0)
	_kontrol("B3 gece: plaza.gece_modu açık, 3B gece oranı > 0,5", app._plaza.gece_modu and app._plaza._gece > 0.5)
	await _topla("plaza gece")
	await _kaydet("plaza_gece")
	# yoğunluk sınıfı: 22:00–08:00 ve puan > 10
	var yg := Yogunluk.new()
	yg.tz_sn = 0.0
	var d := taban.duplicate(true)
	d["now"] = float(Time.get_unix_time_from_datetime_string("2026-11-25T23:30:00"))
	yg.besle(d, 1000.0)
	_kontrol("B3 gece: Yogunluk.gece() 23:30'da çalışan ofiste doğru (puan %.0f)" % yg.puan_plaza(), yg.gece())
	d["now"] = float(Time.get_unix_time_from_datetime_string("2026-11-25T13:30:00"))
	var yg2 := Yogunluk.new()
	yg2.tz_sn = 0.0
	yg2.besle(d, 1000.0)
	_kontrol("B3 gece: Yogunluk.gece() öğlen yanlış", not yg2.gece())
	# ofiste gece
	var kat_key := String(app._veri["floors"][0]["key"])
	app.kat_ac(kat_key)
	await _bekle(0.9)
	_kontrol("B3 gece: ofis.gece_modu açık (lamba + z)", app._ofis.gece_modu)
	await _topla("ofis gece")
	await _kaydet("ofis_gece")
	app.geri()
	await _bekle(0.55)
	app.saat_degistir(13.5)
	app.yogunluk_zorla("", false, -1)
	await _bekle(0.6)
	# konfeti
	var sayi0: int = app.konfeti_say
	app.konfeti_baslat()
	await _bekle(0.7)
	_kontrol("B3 konfeti: plazada başladı ve aktif", app.konfeti_aktif() and app.konfeti_say == sayi0 + 1)
	await _topla("plaza konfeti")
	await _kaydet("konfeti")
	await _bekle(2.0)
	_kontrol("B3 konfeti: 2 sn sonra bitti, zamanlayıcı durdu", not app.konfeti_aktif() and app._konfeti_tm.is_stopped())
	# rekor olayı: konfeti her durumda, kart ayar kapalıyken yok
	var kart0: int = app._bildirim.kart_say
	var sayi1: int = app.konfeti_say
	var rekor := {"tur": "rekor", "sayi": 5, "zaman": 1795600000.0, "simdi": 1795600000.0, "metin": "Yeni rekor: 5 iş aynı anda!"}
	app._v8_olay(rekor)
	await _bekle(0.6)
	_kontrol("B3 rekor: ayar kapalı (varsayılan) -> konfeti var, bildirim kartı YOK", app.konfeti_say == sayi1 + 1 and app._bildirim.kart_say == kart0 and not bool(app.bildir["rekor"]))
	await _bekle(2.0)
	app.bildir["rekor"] = true
	app._v8_olay(rekor)
	await _bekle(0.8)
	_kontrol("B3 rekor: ayar açıkken bildirim kartı geliyor", app._bildirim.kart_say == kart0 + 1)
	_kontrol("B3 rekor: kart sessiz (ses çalmadı)", app._bildirim.son_ses != "rekor")
	app.bildir["rekor"] = false
	await _bekle(1.0)

# ---------------------------------------------------------------- 10) gun_sonu / rekor olayları
## Görünen bildirim kartı kapanana kadar bekle (sıradaki olay arkasında kalmasın).
func _kart_bitsin() -> void:
	for i in 120:
		if app._bildirim.pencere == null and app._bildirim.kuyruk.is_empty():
			return
		await _bekle(0.1)

func _bolum_olaylar() -> void:
	print("== olaylar")
	await _plazaya()
	await _kart_bitsin()
	app._bildirim.kuyruk.clear()
	app._bildirim.kal_sn = 2.5
	var g := pz.gun(D2)
	var e := Olaylar.gun_sonu_olayi(g, "a", float(Time.get_unix_time_from_datetime_string(D2 + "T23:10:00")))
	var ic := Kart.icerik(e)
	_not("gun_sonu kartı", ic)
	_kontrol("gun_sonu kart içeriği: 'sen ≈… sa, ekip ≈… sa' + 'N görev · en çalışkan: …'", String(ic["orta"]).begins_with("sen ≈") and String(ic["alt"]).find("görev") >= 0 and String(ic["alt"]).find("en çalışkan:") >= 0)
	var kart0: int = app._bildirim.kart_say
	app._v8_olay(e)
	await _bekle(0.9)
	_kontrol("gun_sonu: kart geldi (ayar açık)", app._bildirim.kart_say == kart0 + 1 and app._bildirim.pencere != null)
	_kontrol("gun_sonu: bitti sesi çalındı (ses açıksa)", app._bildirim.son_ses == "gun_sonu" or not app.ses_acik)
	if app._bildirim.pencere != null:
		await _topla("kart gun_sonu")
		_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_gun_sonu")
	_kontrol("gun_sonu: kart metni çizildi ('Mesai Defteri · günün özeti')", _yazi_var("Mesai Defteri"))
	# rekor kartı içeriği
	var ri := Kart.icerik({"tur": "rekor", "metin": "Yeni rekor: 5 iş aynı anda!"})
	_kontrol("rekor kart içeriği: 'Yeni rekor' + 'N iş aynı anda'", String(ri["ust"]) == "Yeni rekor" and String(ri["orta"]).find("aynı anda") >= 0)
	await _bekle(3.4)
	# ayar kapalıyken: kart yok
	var kart1: int = app._bildirim.kart_say
	app.bildir_ayarla("gun_sonu", false)
	app._v8_olay(e)
	await _bekle(0.6)
	_kontrol("gun_sonu: ayar kapalıyken kart YOK, puantaj.gun_sonu_acik=false", app._bildirim.kart_say == kart1 and not pz.gun_sonu_acik)
	app.bildir_ayarla("gun_sonu", true)
	_kontrol("gun_sonu: ayar açılınca puantaj.gun_sonu_acik=true, ayar dosyasında gun_sonu_bildirim=true", pz.gun_sonu_acik and bool(_ayar_oku().get("gun_sonu_bildirim", false)))
	# gerçek yol: veri_ver -> Olaylar.gun_sonu_kontrol -> _v8_olay
	await _kart_bitsin()
	pz.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T23:30:00"))
	pz._bildirildi.erase(D2)
	app.v8_gecmis.clear()
	var gecmis0: int = app.v8_gecmis.size()
	var kart2: int = app._bildirim.kart_say
	_ver(_kaynak())
	await _bekle(0.9)
	var yeni_gun_sonu := false
	for x in app.v8_gecmis:
		if String(x.get("tur", "")) == "gun_sonu":
			yeni_gun_sonu = true
	_kontrol("gun_sonu: gerçek yol (veri_ver, 23:30, ekip ≥ 30 dk) olay üretti ve kart geldi", yeni_gun_sonu and app.v8_gecmis.size() > gecmis0 and app._bildirim.kart_say == kart2 + 1)
	_kontrol("gun_sonu: günde bir kez (aynı gün tekrar üretilmedi)", pz.bildirildi_mi(D2))
	var n_gs := 0
	_ver(_kaynak())
	_ver(_kaynak())
	for x in app.v8_gecmis:
		if String(x.get("tur", "")) == "gun_sonu":
			n_gs += 1
	_kontrol("gun_sonu: tekrar veri turlarında yeni olay yok (toplam %d)" % n_gs, n_gs == 1)
	pz.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	await _bekle(3.2)
	app._bildirim.kal_sn = 6.0

# ---------------------------------------------------------------- 11) ayarlar menüsü
func _bolum_ayarlar() -> void:
	print("== ayarlar")
	await _plazaya()
	_kontrol("B4 ayar: test modu kendi ayar dosyasını kullanıyor (%s)" % String(app._ayar_yol).get_file(), String(app._ayar_yol).ends_with("_test.json"))
	app._tepsi._doldur()
	var ab: PopupMenu = app._tepsi._alt_bildir
	var adlar: Array = []
	var durum := {}
	for i in ab.item_count:
		adlar.append(ab.get_item_text(i))
		durum[ab.get_item_text(i)] = ab.is_item_checked(i)
	_not("bildirim türleri", durum)
	_kontrol("B4 ayar: Bildirimler alt menüsünde 'Gün sonu özeti', 'Rekor' ve (v10.4) 'İzin istemi' var (7 tür)", ab.item_count == 7 and "Gün sonu özeti" in adlar and String(adlar[5]).begins_with("Rekor") and String(adlar[6]) == "İzin istemi")
	_kontrol("B4 ayar: varsayılan gün sonu AÇIK, rekor KAPALI", bool(durum["Gün sonu özeti"]) and not bool(durum[adlar[5]]))
	var es: PopupMenu = app._tepsi._alt_esik
	var esik_ad: Array = []
	for i in es.item_count:
		esik_ad.append(es.get_item_text(i))
	_kontrol("B4 ayar: 'Mesai eşiği' alt menüsü 5 dk / 10 dk / 15 dk", esik_ad == ["5 dk", "10 dk", "15 dk"] and es.is_item_checked(1))
	var ana: Array = []
	for i in app._tepsi.menu.item_count:
		ana.append(app._tepsi.menu.get_item_text(i))
	_kontrol("B4 ayar: ana menüde 'Mesai eşiği' alt menüsü var", "Mesai eşiği" in ana)
	# rekor aç / kapa
	app._tepsi._calistir(45)
	_kontrol("B4 ayar: Rekor açıldı, ayar dosyasına yazıldı", bool(app.bildir["rekor"]) and bool((_ayar_oku().get("bildir", {}) as Dictionary).get("rekor", false)))
	app._tepsi._calistir(45)
	_kontrol("B4 ayar: Rekor tekrar kapandı", not bool(app.bildir["rekor"]))
	app._tepsi._calistir(44)
	_kontrol("B4 ayar: Gün sonu kapatıldı (bildir + puantaj + dosya)", not bool(app.bildir["gun_sonu"]) and not pz.gun_sonu_acik and not bool(_ayar_oku().get("gun_sonu_bildirim", true)))
	app._tepsi._calistir(44)
	_kontrol("B4 ayar: Gün sonu yeniden açıldı", bool(app.bildir["gun_sonu"]) and pz.gun_sonu_acik)
	# mesai eşiği
	app._tepsi._calistir(60)
	_kontrol("B4 ayar: Mesai eşiği 5 dk -> uygulama, puantaj ve ayar dosyası 300 sn", app.mesai_esik_sn == 300 and int(pz.esik_sn) == 300 and int(_ayar_oku().get("puantaj_esik_sn", 0)) == 300)
	app._tepsi._doldur()
	_kontrol("B4 ayar: menü yeniden açılınca 5 dk işaretli", app._tepsi._alt_esik.is_item_checked(0) and not app._tepsi._alt_esik.is_item_checked(1))
	app._tepsi._calistir(62)
	_kontrol("B4 ayar: Mesai eşiği 15 dk -> 900 sn", app.mesai_esik_sn == 900 and int(pz.esik_sn) == 900)
	app._tepsi._calistir(61)
	_kontrol("B4 ayar: Mesai eşiği 10 dk (varsayılan) geri geldi", app.mesai_esik_sn == 600 and int(pz.esik_sn) == 600 and int(_ayar_oku().get("puantaj_esik_sn", 0)) == 600)
	# eşik değişimi arka planda yeniden hesap başlatır: bitene kadar bekle (yoksa kapatma bekler)
	for i in 80:
		if pz.isle():
			break
		await _bekle(0.1)
	pz.esik_sn = 600.0
	_sentetik_gunler()   # eşik değişimi günleri fikstürden yeniden hesapladı: zengin sentetik veri geri
	app._ekip_onb_t = -100.0
	app._ayin_onb_t = -100.0
	await _bekle(0.3)

# ---------------------------------------------------------------- 12) lejant
func _bolum_lejant() -> void:
	print("== lejant")
	await _plazaya()
	app.lejant_ac()
	await _topla("lejant")
	_kontrol("B5 lejant: açıldı", app._lejant_acik)
	_kontrol("B5 lejant: yoğunluk seviyeleri (sakin / normal / yoğun / haldır huldur) açıklamalarıyla", _yazi_var("Ofis yoğunluğu") and _yazi_var("sakin") and _yazi_var("normal") and _yazi_var("yoğun") and _yazi_var("haldır huldur") and _yazi_icerir("BUSY!"))
	_kontrol("B5 lejant: Puantaj satırı ve açılış yolları", _yazi_var("Puantaj (Mesai Defteri)") and _yazi_icerir("tabela"))
	_kontrol("B5 lejant: eski durum açıklamaları duruyor", (_yazi_var("Claude sana soru sordu") or _yazi_icerir("cevabını bekliyor")))
	await _kaydet("lejant")
	app._input(_tus(KEY_ESCAPE))
	_kontrol("B5 lejant: Esc kapatır", not app._lejant_acik)
	app.lejant_ac()
	app.fare_tikla(Vector2(200, 300), MOUSE_BUTTON_LEFT)
	_kontrol("B5 lejant: tıklama kapatır", not app._lejant_acik)

# ---------------------------------------------------------------- 13) yeniden hesap
func _bolum_yeniden_hesap() -> void:
	print("== yeniden hesap")
	# (a) Puantaj düzeyinde: Isimler ad atayınca "<Şirket> müdürü" yer tutucusu yeniden hesapla ile gider
	_sil("user://puantaj_v8_test/yh")
	var p := Puantaj.new(TEST_KOK, "user://puantaj_v8_test/yh", TEST_AYAR)
	p.tz_sn = 0.0
	p.esik_sn = 600.0
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	p.okuyucu.sirketler = {"Alfa": ["alfa"]}
	p.okuyucu.ad_haritasi = {}
	p.tara_senkron()
	var once := p.gun("2026-11-24")["calisan"] as Dictionary
	var yer_tutucu_once := false
	for ad in once:
		if String(ad).ends_with(" müdürü"):
			yer_tutucu_once = true
	_kontrol("yeniden hesap: ilk taramada yer tutucu müdür adı var (%s)" % ",".join(PackedStringArray(once.keys().filter(func(a): return String(a).ends_with(" müdürü")))), yer_tutucu_once)
	Isimler.havuz_atama["Alfa"] = "Felix"
	Isimler.havuz_atama["gama"] = "Juno"
	Isimler.havuz_atama["delta"] = "Milo"
	var basladi := p.yeniden_hesapla()
	var biti := false
	for i in 100:
		await _bekle(0.1)
		if p.isle():
			biti = true
			break
	var sonra := p.gun("2026-11-24")["calisan"] as Dictionary
	var yer_tutucu_sonra := false
	for ad in sonra:
		if String(ad).ends_with(" müdürü"):
			yer_tutucu_sonra = true
	_kontrol("yeniden hesap: başladı ve bitti (iş parçacığında)", basladi and biti)
	_kontrol("yeniden hesap: günlük kayıtta yer tutucu kalmadı, 'Felix' yazıyor", not yer_tutucu_sonra and sonra.has("Felix"))
	Isimler.havuz_atama.erase("Alfa")
	Isimler.havuz_atama.erase("gama")
	Isimler.havuz_atama.erase("delta")
	p.kapat()
	# (b) uygulama tarafı: ilk tarama + ilk veri sonrası bir kez
	var gercek: Puantaj = app.puantaj
	app.puantaj = p
	app._yeniden_hesap_bekle = true
	app._ilk_veri = false
	app._yeniden_hesap_say = 0
	app._tara()
	_kontrol("yeniden hesap: Isimler ad atamadan (ilk veri yok) tetiklenmez", app._yeniden_hesap_say == 0)
	app._ilk_veri = true
	app._tara()
	_kontrol("yeniden hesap: ilk tarama + ilk veri sonrası tetiklendi (1)", app._yeniden_hesap_say == 1 and not app._yeniden_hesap_bekle)
	for i in 100:
		await _bekle(0.1)
		if p.isle():
			break
	app._tara()
	app._tara()
	_kontrol("yeniden hesap: yalnız bir kez (sayaç %d)" % app._yeniden_hesap_say, app._yeniden_hesap_say == 1)
	p.kapat()
	app.puantaj = gercek
	_sil("user://puantaj_v8_test/yh")

# ---------------------------------------------------------------- 14) şerit
func _serit_resim(ad: String) -> void:
	await _kare(3)
	var s: Serit = app._serit
	if s != null and s.pencere != null:
		_kaydet_img(s.pencere.get_texture().get_image(), ad)

func _bolum_serit() -> void:
	print("== serit")
	await _plazaya()
	_ver(taban.duplicate(true))
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	_kontrol("B3 şerit: 3B sahneler, pano ve kariyer kartı serbest", app._plaza == null and app._ofis == null and app._detay == null and app._pano == null and app._kariyer == null)
	var calisan := taban.duplicate(true)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	# sakin: boş ofis -> tek satır, Puantaj metni
	var bos := _hepsi_bos(taban)
	app.yogunluk_zorla("sakin", false, 0)
	_ver(bos)
	app.olay_gorsel.sifirla()   # v8b: bitti rozeti 60 sn kalır (şerit tam modda); sakin hali için sıfırla
	await _bekle(0.5)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
	await _bekle(0.9)
	await _topla("serit sakin")
	var ekip_s := float(pz.bugun()["ekip_sn"])
	_kontrol("B3 şerit sakin: seviye sakin, tek satır (yükseklik %d), Puantaj'lı geniş hap (%d)" % [s.yuk, s.genislik], s.seviye == "sakin" and s.yuk == Serit.YUK_SAKIN and s.genislik == Serit.SAKIN_V8 and s.pencere.size.x == Serit.SAKIN_V8)
	_kontrol("B3 şerit sakin: '☕ Ofis sakin · bugün ekip ≈%s mesai yaptı'" % Olaylar.sure_metni(ekip_s), _yazi_var("Ofis sakin · bugün ekip ≈" + Olaylar.sure_metni(ekip_s) + " mesai yaptı"))
	await _serit_resim("serit_sakin")
	# normal / yoğun / haldır huldur: iş var
	_ver(calisan)
	for sv in ["normal", "yogun", "haldir"]:
		app.yogunluk_zorla(sv, false, 5)
		await _bekle(1.2)
		if s.olay_aktif():
			s._olay["bitis"] = Time.get_ticks_msec()
			await _bekle(0.5)
		await _topla("serit " + sv)
		_kontrol("B3 şerit %s: seviye uygulandı, iki satır" % sv, s.seviye == sv and s.yuk == Serit.YUK)
		if sv == "yogun" or sv == "haldir":
			_kontrol("B3 şerit %s: şirket rengi bloğu nabız atıyor (nabız aktif, değer 0..1)" % sv, s.nabiz_aktif() and s.nabiz() >= 0.0 and s.nabiz() <= 1.0)
			var v0 := s.nabiz()
			await _bekle(0.5)
			var v1 := s.nabiz()
			_kontrol("B3 şerit %s: nabız zamanla değişiyor (%.2f -> %.2f)" % [sv, v0, v1], absf(v1 - v0) > 0.02)
		else:
			_kontrol("B3 şerit normal: nabız yok", not s.nabiz_aktif())
		if sv == "haldir":
			_kontrol("B3 şerit haldır huldur: 2. satır '🔥 haldır huldur: 5 iş aynı anda'", s.satir2_metni() == "haldır huldur: 5 iş aynı anda" and _yazi_var("haldır huldur: 5 iş aynı anda"))
		await _serit_resim("serit_" + sv)
	# konfeti
	app.yogunluk_zorla("", false, -1)
	await _bekle(0.5)
	s.konfeti_baslat()
	await _bekle(0.6)
	_kontrol("B3 şerit konfeti: aktif", s.konfeti_aktif())
	await _serit_resim("serit_konfeti")
	await _bekle(2.0)
	_kontrol("B3 şerit konfeti: 2 sn sonra bitti", not s.konfeti_aktif())
	# şerit olayları: gun_sonu (açık) şeritte görünür, rekor (kapalı) görünmez
	await _kart_bitsin()
	var g := pz.gun(D2)
	var e := Olaylar.gun_sonu_olayi(g, "a", float(Time.get_unix_time_from_datetime_string(D2 + "T23:10:00")))
	var k0: int = app._bildirim.kart_say
	app._v8_olay(e)
	await _bekle(0.7)
	_kontrol("B3 şerit: gun_sonu olayı şeritte (2. satır 'sen ≈… sa, ekip ≈… sa · N görev…') ve kart yolunda", s.olay_aktif() and s.satir2_metni().begins_with("sen ≈") and app._bildirim.kart_say == k0 + 1)
	await _topla("serit gun sonu")
	await _serit_resim("serit_gun_sonu")
	s._olay["bitis"] = Time.get_ticks_msec()
	await _bekle(0.6)
	var k1: int = app._bildirim.kart_say
	var sayi: int = app.konfeti_say
	app._v8_olay({"tur": "rekor", "sayi": 6, "zaman": 1795600000.0, "simdi": 1795600000.0, "metin": "Yeni rekor: 6 iş aynı anda!"})
	await _bekle(0.5)
	_kontrol("B3 şerit: rekor (ayar kapalı) şeritte metin yok, kart yok; konfeti şeritte başladı", not s.olay_aktif() and app._bildirim.kart_say == k1 and app.konfeti_say == sayi + 1 and s.konfeti_aktif())
	await _bekle(2.2)
	app.bildir["rekor"] = true
	app._v8_olay({"tur": "rekor", "sayi": 7, "zaman": 1795600000.0, "simdi": 1795600000.0, "metin": "Yeni rekor: 7 iş aynı anda!"})
	await _bekle(0.5)
	_kontrol("B3 şerit: rekor ayarı açıkken şeritte 'Yeni rekor: 7 iş aynı anda!' (🔥)", s.olay_aktif() and s.satir2_metni() == "Yeni rekor: 7 iş aynı anda!")
	await _serit_resim("serit_rekor")
	app.bildir["rekor"] = false
	s._olay["bitis"] = Time.get_ticks_msec()
	# bildirim modu: 3B yok, konfeti yok
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	var sayi2: int = app.konfeti_say
	app.konfeti_baslat()
	_kontrol("B3 bildirim modu: 3B yok, konfeti gösterilmez (yalnız sayaç)", app._plaza == null and app._pano == null and not app.konfeti_aktif() and app.konfeti_say == sayi2 + 1)
	app.mod_uygula("plaza")
	await _bekle(1.0)
	_kontrol("v8: plazaya dönüş sağlam (pano/kariyer yeniden kuruldu)", app.mod == "plaza" and app._pano != null and app._kariyer != null and app.gorunum == "plaza")
	app.yogunluk_zorla("", false, -1)

# ---------------------------------------------------------------- okunurluk özeti
func _bolum_okunurluk_ozet() -> void:
	var liste: Array = tum.values()
	for e in liste:
		e["oran"] = Yazi.oran(e["fg"], e["bg"])
	liste.sort_custom(func(a, b): return a["oran"] < b["oran"])
	var gec := 0
	var kal := 0
	var min_px := 999
	var min_oran := 999.0
	for e in liste:
		var ok: bool = e["oran"] >= 4.5 and e["px"] >= 11
		if ok:
			gec += 1
		else:
			kal += 1
			print("  GECMEZ: '%s' %dpx fg=%s bg=%s oran=%.2f (%s)" % [String(e["m"]).substr(0, 40), e["px"], (e["fg"] as Color).to_html(false), (e["bg"] as Color).to_html(false), e["oran"], ",".join(e["nerede"]).substr(0, 50)])
		min_px = mini(min_px, e["px"])
		min_oran = minf(min_oran, e["oran"])
	print("OKUNURLUK: %d stil · geçen %d · GEÇMEZ %d · en küçük font %d px · en düşük kontrast %.2f" % [liste.size(), gec, kal, min_px, min_oran])
	_kontrol("okunurluk (qa_olcum_v3 ölçütü): %d yazı stili, en küçük %d px (≥ 11), en düşük kontrast %.2f (≥ 4,5)" % [liste.size(), min_px, min_oran], kal == 0 and liste.size() > 40)
