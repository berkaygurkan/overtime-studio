extends SceneTree
## Overtime v9.5 cila + v10a testi (şerit + puantaj panosu): etiketli sayaç çipi, bekleme yaşı (şerit 1./2. satır, sol blok), en uzun bekleyen önce,
## nabız hızı (30 dk), bağlam halkası + "≈312k" (yalnız uyarı/devir), devir satırı, arka plan satırı; pano: Pts/Paz kısaltmaları, paralel toplam notu,
## ekip ekseni değer etiketi, okunurluk (>= 11 px). YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_serit_cila.gd
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 0 -Betik res://tools/ekran_serit_cila.gd
## Veri iki modda da test fikstüründen gelir (deterministik; saat Bekleme.sahte_sn = fikstür "now"). Çıktı: shots/v95c_*.png
const FIKSTUR := "res://tests/fixtures/puantaj/kok"
const TEST_KOK := "user://puantaj_v95c_test/kok"
const TEST_VERI := "user://puantaj_v95c_test/veri"
const TEST_AYAR := "user://puantaj_v95c_test/yok_ayar.json"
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
	return ProjectSettings.globalize_path("res://shots/v95c_%s.png" % ad)
func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _dk(n: int) -> String:
	return Dil.t("%d dk") % n

func _bek(n: int) -> String:
	return Dil.t("%d bekliyor") % n

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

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
	_sil("user://puantaj_v95c_test")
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


# ---------------------------------------------------------------- yardımcılar
func _serit_img() -> Image:
	return app._serit.pencere.get_texture().get_image()

func _ekran_img(ad: String) -> void:
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

## Yazı kaydı topla (okunurluk dahil); son kaydı sakla.
func _topla(ad: String) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	if app._serit != null:
		app._serit._yenile()
	for kg in [app._pano]:
		if kg != null:
			kg.queue_redraw()
			if kg._ic:
				kg._ic.queue_redraw()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	_son_kayit = Yazi.kayit.duplicate()
	for k in _son_kayit:
		var key := "%d|%s|%s" % [k["px"], (k["fg"] as Color).to_html(false), (k["bg"] as Color).to_html(false)]
		if not tum.has(key):
			tum[key] = {"m": k["m"], "px": k["px"], "fg": k["fg"], "bg": k["bg"], "nerede": [ad]}

func _yazi_tam(m: String) -> bool:
	for k in _son_kayit:
		if String(k["m"]) == m:
			return true
	return false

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

func _idx(mid: String) -> int:
	return app._serit._idx_of(mid)

func _odak(mid: String) -> void:
	var s: Serit = app._serit
	var i := _idx(mid)
	if i >= 0:
		s._odak_ata(s.isler[i])
	s._sat2 = 0
	s._yenile()

func _satir_ara(it: Dictionary, parca: String) -> int:
	var a: Array = it.get("satirlar", [])
	for i in a.size():
		if String(a[i]["m"]).find(parca) >= 0:
			return i
	return -1

# ---------------------------------------------------------------- başlangıç
func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	Bekleme.sahte_sn = float(taban["now"])   # her iki modda aynı saat: m2 tam 15 dk bekliyor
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
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " puantaj hazir=", pz.hazir_mi)
	await _bolum_serit()
	await _bolum_pano()
	_bolum_okunurluk()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	pz.kapat()
	_sil("user://puantaj_v95c_test")
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

func _ayar_oku() -> Dictionary:
	if not FileAccess.file_exists(app._ayar_yol):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(app._ayar_yol))
	return d if d is Dictionary else {}

func _ayar_yaz(d: Dictionary) -> void:
	var fa := FileAccess.open(app._ayar_yol, FileAccess.WRITE)
	fa.store_string(JSON.stringify(d))

# ---------------------------------------------------------------- şerit
func _bolum_serit() -> void:
	print("== serit")
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	app.olay_gorsel.sifirla()
	s.fare_ustunde(true)   # otomatik döngü donsun (test kararlılığı)
	_ver(taban.duplicate(true))
	await _bekle(0.6)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
		await _bekle(0.6)
	_kontrol("şerit hazır (oturum %d, bekleyen %d)" % [s.isler.size(), s.bekleyen], s != null and s.pencere != null and s.bekleyen == 1 and s.isler.size() >= 3)
	# --- 1) etiketli sayaç çipi
	var sm := s.sayac_metni()
	_not("sayac_metni", sm)
	_kontrol("sayaç metni 'bekliyor' içeriyor ('%s')" % sm, sm.find(Dil.t("bekliyor")) >= 0)
	_kontrol("sayaç metni en eski yaşı gösteriyor: '15 dk'", sm.find(_dk(15)) >= 0)
	_odak("m2")
	await _bekle(0.6)
	await _topla("serit m2")
	_kontrol("çip çiziliyor: '1 bekliyor · 15 dk'", _yazi_tam(_bek(1) + " · " + _dk(15)))
	_kontrol("sol blok: 'bekliyor · 15 dk' (yaş)", _yazi_tam(Dil.t("bekliyor") + " · " + _dk(15)) or _yazi_tam(Dil.t("BEKLİYOR") + " · " + _dk(15)))
	var it2: Dictionary = s.guncel_is()
	_kontrol("2. satır kaynağı 'Seni bekliyor · 15 dk' biçiminde", _satir_ara(it2, Dil.t("Seni bekliyor · %s") % _dk(15)) >= 0)
	s._sat2 = maxi(0, _satir_ara(it2, Dil.t("Seni bekliyor · %s") % _dk(15)))
	s._kay2 = 1.0
	s._onc_satir = ""
	await _topla("serit m2 satir2")
	_not("satir2 / olay / sat2", [s.satir2_metni(), s.olay_aktif(), s._sat2, s._odak_mid])
	_kontrol("2. satır çiziliyor: 'Seni bekliyor · 15 dk'", _yazi_var(Dil.t("Seni bekliyor · %s") % _dk(15)))
	_kontrol("normal bağlamda (m2 ≈120k) halka/'≈' metni yok", not s._baglam_goster(it2) and not _yazi_icerir("≈120k") and not _yazi_icerir("≈312k"))
	_kontrol("renk: 15 dk kehribar koyu ton, kırmızı değil", Bekleme.renk(900.0) == Bekleme.KEHRIBAR_KOYU and Bekleme.renk(900.0).r > Bekleme.renk(900.0).g)
	_kaydet_img(_serit_img(), "serit_bekliyor")
	# --- 3) bağlam uyarı (m1: arka plan + 312k)
	_odak("m1")
	await _bekle(0.6)
	await _topla("serit m1")
	var it1: Dictionary = s.guncel_is()
	_kontrol("bağlam uyarı: m1 için halka gösterilir ve '≈312k' çiziliyor", s._baglam_goster(it1) and _yazi_tam("≈312k"))
	_kontrol("bağlam uyarı: devir satırı yok (yalnız devirde)", _satir_ara(it1, Dil.t(" · yeni oturum öner").trim_prefix(" · ")) < 0)
	_kaydet_img(_serit_img(), "serit_baglam_uyari")
	# --- 4) arka plan satırı
	var ar := _satir_ara(it1, Dil.t("arka planda komut çalışıyor"))
	_kontrol("arka plan: m1 satırlarında 'arka planda komut çalışıyor' var (idx %d)" % ar, ar >= 0)
	s._sat2 = maxi(ar, 0)
	s._kay2 = 1.0
	s._onc_satir = ""
	await _topla("serit m1 arka")
	_not("arka satir2 / olay / sat2", [s.satir2_metni(), s.olay_aktif(), s._sat2, s._odak_mid])
	_kontrol("arka plan satırı çiziliyor", _yazi_var(Dil.t("arka planda komut çalışıyor")))
	# --- bağlam devir (m3: 430k) + 2. satır
	_odak("m3")
	await _bekle(0.6)
	await _topla("serit m3")
	var it3: Dictionary = s.guncel_is()
	_kontrol("bağlam devir: m3 halka + '≈430k'", s._baglam_goster(it3) and _yazi_tam("≈430k"))
	var dv := _satir_ara(it3, Dil.t("Bağlam %s · yeni oturum öner") % "≈430k")
	_kontrol("devir: 2. satır döngüsünde 'Bağlam ≈430k · yeni oturum öner' (idx %d)" % dv, dv >= 0)
	s._sat2 = maxi(dv, 0)
	s._kay2 = 1.0
	s._onc_satir = ""
	await _topla("serit m3 devir")
	_kontrol("devir satırı çiziliyor", _yazi_var(Dil.t("Bağlam %s · yeni oturum öner") % "≈430k"))
	_kaydet_img(_serit_img(), "serit_baglam_devir")
	# --- 2) iki bekleyen: en uzun önce, nabız hızı
	var d2 := taban.duplicate(true)
	for fl in d2["floors"]:
		for m in fl["managers"]:
			if String(m["id"]) == "m3":
				m["state"] = "waiting"
				m["soru"] = "Bu paneli yayına alalım mı?"
				m["recap"] = ""
				m["workers"] = []
	_ver(d2)
	await _bekle(0.8)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
		await _bekle(0.6)
	var bek_sira: Array = []
	for it in s.isler:
		if String(it["durum"]) == "waiting":
			bek_sira.append(String(it["mid"]))
	_not("bekleyen sırası", bek_sira)
	_kontrol("bekleyenler arasında en uzun bekleyen önce (m3 33 dk, m2 15 dk): %s" % str(bek_sira), bek_sira == ["m3", "m2"])
	_odak("m3")
	s._don_say = 0
	s._bek_sira = 0
	s.sonraki_oturum()   # bekleyen öncelikli dönüş
	var ilk := s._odak_mid
	_kontrol("dönüş: bekleyen hedefi (m2/m3) (%s)" % ilk, ilk == "m2" or ilk == "m3")
	_odak("m3")
	await _bekle(0.6)
	var cip := s.sayac_metni()
	_kontrol("iki bekleyen: sayaç '%s' (2 bekliyor · 33 dk)" % cip, cip.find(_bek(2)) >= 0 and cip.find(_dk(33)) >= 0)
	_kontrol("30 dk üstü: nabız periyodu 1 sn (2× hızlı), 15 dk: 2 sn", Bekleme.nabiz_sn(s.en_eski_yas()) == 1.0 and Bekleme.nabiz_sn(900.0) == 2.0)
	s._animasyon()
	_kontrol("30 dk üstü: animasyon zamanlayıcısı 0,25 sn (≈4 fps)", absf(s._anim.wait_time - 0.25) < 0.001)
	await _topla("serit iki")
	_kontrol("çip çiziliyor: '2 bekliyor · 33 dk'", _yazi_tam(_bek(2) + " · " + _dk(33)))
	_kontrol("sol blok yaşı: 'bekliyor · 33 dk'", _yazi_tam(Dil.t("bekliyor") + " · " + _dk(33)) or _yazi_tam(Dil.t("BEKLİYOR") + " · " + _dk(33)))
	_kaydet_img(_serit_img(), "serit_iki_bekleyen")
	await _bolum_suruyor()
	_ver(taban.duplicate(true))
	await _bekle(0.5)
	app.mod_uygula("plaza")
	await _bekle(1.0)

## v10.6: "sürüyor · N dk" — çalışan müdürün (m1) arka plan komutu ilk satırda; bekleyen müdürde (m2) soru satırından sonra.
func _bolum_suruyor() -> void:
	var s: Serit = app._serit
	var now := float(taban["now"])
	var d3 := taban.duplicate(true)
	for fl in d3["floors"]:
		for m in fl["managers"]:
			if String(m["id"]) == "m1":
				m["arka_ts"] = now - 14.0 * 60.0 - 10.0
			elif String(m["id"]) == "m2":
				m["arka_plan"] = true
				m["arka_ts"] = now - 20.0 * 60.0 - 10.0
	_ver(d3)
	await _bekle(0.8)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
		await _bekle(0.6)
	_odak("m1")
	await _bekle(0.4)
	var b1 := Dil.t("arka plan komutu · %s") % Bekleme.suruyor_metni(14.0 * 60.0 + 10.0)
	var i1 := _satir_ara(s.guncel_is(), b1)
	_kontrol("sürüyor: m1 (çalışıyor) ilk satır '%s' (idx %d)" % [b1, i1], i1 == 0)
	s._sat2 = maxi(i1, 0)
	s._kay2 = 1.0
	s._onc_satir = ""
	await _topla("serit suruyor m1")
	_kontrol("sürüyor: m1 satırı çiziliyor", _yazi_var(b1))
	_kaydet_img(_serit_img(), "serit_suruyor_calisan")
	_odak("m2")
	await _bekle(0.4)
	var it2: Dictionary = s.guncel_is()
	var b2 := Dil.t("arka plan komutu · %s") % Bekleme.suruyor_metni(20.0 * 60.0 + 10.0)
	var i2 := _satir_ara(it2, b2)
	_kontrol("sürüyor: m2 (bekliyor) arka satırı soru satırından sonra (idx %d)" % i2, i2 > 0 and String(it2["satirlar"][0]["tur"]) == "bekliyor")
	s._sat2 = maxi(i2, 0)
	s._kay2 = 1.0
	s._onc_satir = ""
	await _topla("serit suruyor m2")
	_kontrol("sürüyor: m2 satırı çiziliyor", _yazi_var(b2))
	_kontrol("sürüyor: süresiz eski metin artık yok", not _yazi_tam(Dil.t("arka planda komut çalışıyor")))
	_kaydet_img(_serit_img(), "serit_suruyor_bekliyor")

# ---------------------------------------------------------------- pano
func _bolum_pano() -> void:
	print("== pano")
	_ver(taban.duplicate(true))
	app.puantaj_ac()
	await _bekle(0.7)
	_kontrol("pano açıldı", app.gorunum == "puantaj" and app._pano.visible)
	var gun_beklenen := Dil.ta(["Per", "Cum", "Cts", "Paz", "Pts", "Sal", "Çar"])
	for i in 2:
		app._pano.sekme_ayarla(i)
		await _bekle(0.3)
		await _topla("pano sekme %d" % i)
		_kontrol("pano sekme %d: paralel toplam notu çiziliyor" % i, _yazi_icerir(Dil.t("Paralel çalışan işçilerin toplamı; 24 saati aşabilir")))
		var eksik: Array = []
		for g in gun_beklenen:
			if not _yazi_tam(g):
				eksik.append(g)
		_kontrol("pano sekme %d: gün adları %s (eksik %s)" % [i, str(gun_beklenen), str(eksik)], eksik.is_empty())
		_kontrol("pano sekme %d: eski 'Pzt'/'Cmt' kısaltması yok, 'Pts' ve 'Paz' ayrı" % i, not _yazi_tam("Pzt") and not _yazi_tam("Cmt") and _yazi_tam(Dil.t("Pts")) and _yazi_tam(Dil.t("Paz")))
		_kontrol("pano sekme %d: ekip ekseni değer etiketi '≈13,9 sa' (en yüksek çubuk)" % i, _yazi_tam(PuantajPano.sure(13.9 * 3600.0)))
		_kontrol("pano sekme %d: 'Çar' (bugün vurgusu) çiziliyor" % i, _yazi_tam(Dil.t("Çar")))
		await _ekran_img("pano_" + ["bugun", "hafta"][i])
	app._pano.sekme_ayarla(0)
	app.esc()
	await _bekle(0.6)

func _bolum_okunurluk() -> void:
	var kucuk: Array = []
	var say := 0
	for key in tum:
		var e: Dictionary = tum[key]
		say += 1
		if int(e["px"]) < 11:
			kucuk.append("%s (%dpx)" % [str(e["m"]), int(e["px"])])
	_kontrol("okunurluk: %d farklı yazı stili, hepsi >= 11 px %s" % [say, str(kucuk.slice(0, 5))], kucuk.is_empty() and say > 0)
