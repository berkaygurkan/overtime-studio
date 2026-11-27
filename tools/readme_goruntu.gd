extends SceneTree
## GitHub README görüntüleri (İngilizce, örnek veri: Space Cat / Coffee Shop / Pixel Forge). YALNIZ gizli masaüstünde:
##   $env:OFIS_DIL="en"; .\tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/readme_goruntu.gd -Zaman 300; Remove-Item Env:OFIS_DIL
## Çıktı: shots/readme_*.png (Topla-Goruntuler proje shots/ klasörüne taşır); sonra docs/images/ içine kopyalanır.
## Kareler: plaza, plaza_night, plaza_cutaway, office, details, strip, notification, timesheet, legend. Alfa korunur (dama yok).
## Uygulama kodu değiştirilmez; yalnız genel API (veri_ver, kat_ac, detay_ac, yogunluk_zorla, ...) kullanılır.

const FIKSTUR := "res://tests/fixtures/ornek_model_en.json"
const TEST_KOK := "user://puantaj_readme_test/kok"
const TEST_VERI := "user://puantaj_readme_test/veri"
const TEST_AYAR := "user://puantaj_readme_test/yok_ayar.json"
const D2 := "2026-11-25"

var app: Control
var taban: Dictionary
var _guncel: Dictionary
var pz: Puantaj
var uretilen: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _kaydet(img: Image, ad: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	img.save_png(ProjectSettings.globalize_path("res://shots/readme_%s.png" % ad))
	uretilen.append(ad)
	print("kaydedildi: ", ad, " ", img.get_size())

func _ana(ad: String) -> void:
	await _kare(6)
	_kaydet(root.get_viewport().get_texture().get_image(), ad)

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

func _kat_key(mid: String) -> String:
	for f in _guncel["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return String(f["key"])
	return ""

## Detay kartı için m1'e maddeli son mesaj + local_id (Reply / Open session etkin olsun) ekler.
func _veri_hazirla() -> Dictionary:
	var d := taban.duplicate(true)
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == "m1":
				m["local_id"] = "local_readme-demo"
				m["son_mesaj"] = "Where things stand:
- Boss animations: in progress
- Balance bot: 200 runs queued
- Translations: 0 keys missing"
			elif String(m["id"]) == "m2":
				m["local_id"] = "local_readme-demo2"
				m["soru"] = "Ship v2.1 to staging?"
	return d

# ---------------------------------------------------------------- Puantaj (Timesheet) için sentetik hafta
func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

func _egri(tepeler: Array) -> Array:
	var e: Array = []
	for k in 96:
		var v := 0.0
		for t in tepeler:
			var dd := (float(k) - float(t[0])) / float(t[2])
			v += float(t[1]) * exp(-dd * dd)
		e.append(snappedf(v, 0.01))
	return e

func _calisan(tur: String, sn: int, gorev: int, arac: int, araclar: Dictionary, sirketler: Dictionary, verilen := 0, adim := 0) -> Dictionary:
	return {"tur": tur, "sn": sn, "gorev": gorev, "arac": arac, "araclar": araclar, "sirketler": sirketler, "verilen_is": verilen, "adim": adim}

func _puantaj_kur() -> void:
	_sil("user://puantaj_readme_test")
	DirAccess.make_dir_recursive_absolute(TEST_KOK)
	DirAccess.make_dir_recursive_absolute(TEST_VERI)
	pz = Puantaj.new(TEST_KOK, TEST_VERI, TEST_AYAR)
	pz.tz_sn = 0.0
	pz.esik_sn = 600.0
	pz.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	pz.okuyucu.sirketler = {}
	pz.okuyucu.ad_haritasi = {}
	pz.tara_senkron()
	var ekip_sa := [4.2, 9.6, 7.1, 11.8, 5.5, 13.9, 12.4]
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
			"Space Cat": {"ekip_sn": int(e * 0.50), "gorev": 24 + i * 4},
			"Coffee Shop": {"ekip_sn": int(e * 0.32), "gorev": 12 + i},
			"Pixel Forge": {"ekip_sn": int(e * 0.18), "gorev": 5 + i},
		}
		g["calisan"] = {
			"Max": _calisan("isci", int(e * 0.24), 14 + i, 220 + i * 17, {"Edit": 120 + i * 9, "Bash": 70, "Read": 30}, {"Space Cat": int(e * 0.14), "Coffee Shop": int(e * 0.10)}),
			"Ada": _calisan("isci", int(e * 0.19), 8 + i, 160, {"Bash": 90, "Edit": 50, "Grep": 20}, {"Space Cat": int(e * 0.19)}),
			"Iris": _calisan("isci", int(e * 0.12), 5 + i, 90, {"mcp__blender__execute_blender_code": 60, "Bash": 30}, {"Space Cat": int(e * 0.12)}),
			"Otto": _calisan("isci", int(e * 0.10), 7, 75, {"Bash": 70, "Read": 5}, {"Pixel Forge": int(e * 0.10)}),
			"Pip": _calisan("isci", int(e * 0.06), 11, 55, {"Grep": 30, "Read": 25}, {"Coffee Shop": int(e * 0.06)}),
			"Geronimo": _calisan("mudur", int(e * 0.21), 0, 140, {"Bash": 60, "Edit": 50, "Read": 30}, {"Space Cat": int(e * 0.21)}, 14 + i, 17 + i),
			"Morgan": _calisan("mudur", int(e * 0.08), 0, 40, {"Read": 25, "Edit": 15}, {"Pixel Forge": int(e * 0.08)}, 4, 6),
		}
		g["yogunluk_egri"] = _egri([[10.0, 3.0 + i * 0.2, 4.0], [44.0, 2.2, 5.0], [60.0, 1.8, 4.0], [82.0, 1.0, 5.0]])
		g["rekor_eszaman"] = 3 + (i % 4)
		g["en_yogun_saat"] = Puantaj.en_yogun_saat(g["yogunluk_egri"])
		g["token"] = Puantaj.ornek_token_gun(i, "en" if Dil.en_mi() else "tr")   # v10.3: örnek token defteri
		pz._kilit.lock()
		pz._gunler[tarih] = g
		pz._kilit.unlock()

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	OS.set_environment("OFIS_KISISEL", "0")          # kişisel eşlemeler (gerçek şirket adları) görüntüye girmesin
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kapali")
	DirAccess.remove_absolute("user://ofis_ayarlar_test.json")   # yalnız test ayar dosyası
	var f := FileAccess.open(FIKSTUR, FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	Bekleme.sahte_sn = float(taban["now"])
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app._olaylar.dogrulama_sn = 0.0
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false, "gun_sonu": false, "rekor": false}
	app.ses_acik = false
	app.bosverilen = {}
	app.lejant_goruldu = true
	app.hosgeldin_goruldu = true
	_puantaj_kur()
	app.puantaj = pz
	app._yeniden_hesap_bekle = false
	app._ekip_onb_t = -100.0
	app._ayin_onb_t = -100.0
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(_veri_hazirla())
	await _bekle(2.5)
	app._bildirim.temizle()
	app.olay_gorsel.kayitlar.clear()
	print("floors=", (app._veri.get("floors", []) as Array).size(), " gorunum=", app.gorunum)

	# 1) plaza: kapalı bina, gündüz, normal yoğunluk
	app.plaza_gorunum_ayarla("kapali")
	app.yogunluk_zorla("normal", false, 2)
	await _bekle(1.5)
	await _ana("plaza")
	# 2) gece
	app.saat_zorla = 23.5
	app.saat_degistir(23.5)
	app.yogunluk_zorla("normal", true, 2)
	await _bekle(1.5)
	await _ana("plaza_night")
	app.saat_zorla = 13.5
	app.saat_degistir(13.5)
	# 3) kesit
	app.yogunluk_zorla("normal", false, 2)
	app.plaza_gorunum_ayarla("kesit")
	await _bekle(1.8)
	await _ana("plaza_cutaway")
	# 9) lejant (kapalı bina üstünde)
	app.plaza_gorunum_ayarla("kapali")
	await _bekle(1.2)
	app.lejant_ac()
	await _bekle(0.6)
	await _ana("legend")
	app.lejant_kapat()
	app._ust.queue_redraw()
	await _bekle(0.4)
	# 4) ofis
	app.yogunluk_zorla("yogun", false, 4)
	app.kat_ac(_kat_key("m1"))
	await _gecis_bekle()
	await _bekle(2.5)
	await _ana("office")
	# 5) detay
	app.detay_ac("m1")
	await _gecis_bekle()
	await _bekle(0.8)
	await _ana("details")
	app._detay.kay.ofs = app._detay.kay.maks()
	app._detay._ic.queue_redraw()
	await _bekle(0.5)
	await _ana("details_scrolled")
	app.geri()
	await _gecis_bekle()
	app.geri()
	await _gecis_bekle()
	app.yogunluk_zorla("normal", false, 2)
	# 4b) v10.1: Fable Stüdyo Direktörü ofisi
	if _kat_key("m5") != "":
		app.kat_ac(_kat_key("m5"))
		await _gecis_bekle()
		await _bekle(2.5)
		await _ana("director")
		app.geri()
		await _gecis_bekle()
	# 8) puantaj (This week)
	app.puantaj_ac()
	await _gecis_bekle()
	await _bekle(0.8)
	app._pano.sekme_ayarla(1)
	await _bekle(0.8)
	await _ana("timesheet")
	app.esc()
	await _gecis_bekle()
	# 6) şerit
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	app.olay_gorsel.sifirla()
	s.fare_ustunde(true)
	_ver(_veri_hazirla())
	await _bekle(0.6)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
		await _bekle(0.6)
	var i := s._idx_of("m2")
	if i >= 0:
		s._odak_ata(s.isler[i])
	s._sat2 = 0
	s._yenile()
	await _bekle(0.8)
	_kaydet(s.pencere.get_texture().get_image(), "strip")
	# 7) bildirim kartı
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	var b = app._bildirim
	b.temizle()
	b.kal_sn = 8.0
	await _bekle(0.4)
	var m: Dictionary = app._mudur_bul("m2")
	b.olay(app._olaylar._bilgi("bekliyor", m, app._kat_adi_of("m2"), "m2"))
	await _bekle(1.0)
	if b.pencere != null:
		_kaydet(b.pencere.get_texture().get_image(), "notification")
	else:
		print("UYARI: bildirim penceresi yok")
	b.temizle()
	app.mod_uygula("plaza")
	await _bekle(0.5)
	pz.kapat()
	_sil("user://puantaj_readme_test")
	print("URETILEN: ", uretilen)
	quit(0)
