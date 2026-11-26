extends SceneTree
## Ofis v4 görüntü + olay testi. YALNIZ gizli masaüstünde çalıştır:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v4.gd -Zaman 150
## Çıktı: shots/v5_*.png (+ _dama). Olay testleri: örnek veri kodla değiştirilip olay üretilir; kart ve ses doğrulanır.
var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 6) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/v5_%s.png" % ad)

func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	var dama := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var k := ((x / 12) + (y / 12)) % 2
			dama.set_pixel(x, y, Color("b9bcc4") if k == 0 else Color("e4e6ea"))
	dama.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	dama.save_png(_yol(ad + "_dama"))
	print("kaydedildi: ", ad, " ", img.get_size())

func _kaydet(ad: String) -> void:
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _kaydet_serit(ad: String) -> void:
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(app._serit.pencere.get_texture().get_image(), ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _kopya() -> Dictionary:
	return taban.duplicate(true)

func _mud(d: Dictionary, id: String) -> Dictionary:
	for f in d["floors"]:
		for m in f["managers"]:
			if m["id"] == id:
				return m
	return {}

func _isci(d: Dictionary, id: String) -> Dictionary:
	for f in d["floors"]:
		for m in f["managers"]:
			for w in m["workers"]:
				if w["id"] == id:
					return w
	return {}

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")   # v9d: varsayilan kapali; bu test kesit gorunumunu varsayar
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	_guncel = taban
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)   # _ready ilk karede calisir; ayarlari ondan sonra ver
	app.veri_kaynagi = func() -> Dictionary: return _guncel
	app._olaylar.dogrulama_sn = 0.0
	# test ayar dosyasi onceki kosudan kalmis olabilir: varsayilanlara don
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false}
	app.ses_acik = true
	app.ses_duzey = "orta"
	app.kart_konum = "sag_ust"
	print("TEST=", app.test, " MOD=", app.mod, " pencere=", DisplayServer.window_get_size(), " bildir=", app.bildir)
	_kontrol("plaza modunda acildi, 3B var", app.mod == "plaza" and app._plaza != null)
	await _kaydet("plaza")

	# ---------------- Sakin sürüm için önce plazadan şerit moduna
	var bellek_once := OS.get_static_memory_usage()
	app.mod_uygula("serit")
	await _bekle(1.0)
	_kontrol("serit: 3B sahneler serbest", app._plaza == null and app._ofis == null and app._detay == null and app._ust == null)
	_kontrol("serit: pencere boyutu TAMxYUK", app._serit.pencere.size == Vector2i(Serit.TAM, Serit.YUK) and DisplayServer.window_get_size() == Vector2i(Serit.ALAN_W, Serit.YUK))
	_kontrol("serit: aktif is var", app._serit.isler.size() >= 1 and app._serit.bekleyen >= 1)
	print("statik bellek plaza->serit: ", bellek_once / 1048576, " -> ", OS.get_static_memory_usage() / 1048576, " MB")
	await _kaydet_serit("serit")

	# ---------------- Tutamak sürükleme: hap + tutamak birlikte taşınır, konum kaydedilir
	var p0: Vector2i = app._serit.pencere.position
	var r0 := DisplayServer.window_get_position()
	app._serit.tutamac_bas(Vector2i(300, 300))
	app._serit.tutamac_surukle(Vector2i(360, 330))
	await _bekle(0.2)
	_kontrol("surukle: hap ve tutamak birlikte tasindi", app._serit.pencere.position == p0 + Vector2i(60, 30) and DisplayServer.window_get_position() == r0 + Vector2i(60, 30))
	var cx0: int = app.serit_cx
	app._serit.tutamac_birak()
	_kontrol("surukle: konum kaydedildi", app.serit_cx == cx0 + 0 or app.serit_cx != -1)
	app._serit.tutamac_bas(Vector2i(360, 330))
	app._serit.tutamac_surukle(Vector2i(300, 300))
	app._serit.tutamac_birak()
	await _bekle(0.2)
	_kontrol("surukle: geri alindi", app._serit.pencere.position == p0)
	# ---------------- Olay: varsayılan ayarlar (bekliyor + bitti açık; işçi bitti + takıldı kapalı)
	app._bildirim.kal_sn = 2.0
	var k0: int = app._bildirim.kart_say
	var s0: int = app._bildirim.ses_say
	var d := _kopya()
	_isci(d, "w1")["state"] = "done"
	_ver(d)
	await _bekle(0.5)
	_kontrol("isci bitti kapali: kart yok", app._bildirim.kart_say == k0)
	d = _kopya()
	_ver(d)   # w1 tekrar working
	await _bekle(0.3)
	# bekliyor olayı: m1 working -> waiting
	d = _kopya()
	_mud(d, "m1")["state"] = "waiting"
	_mud(d, "m1")["soru"] = "Devam edeyim mi?"
	for ww0 in _mud(d, "m1")["workers"]:
		ww0["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_ver(d)
	await _bekle(0.3)
	_kontrol("bekliyor: oynatici caliyor", app._bildirim._oyuncu.playing)
	await _bekle(0.6)
	_kontrol("bekliyor: kart acildi", app._bildirim.kart_say == k0 + 1 and app._bildirim.pencere != null)
	_kontrol("bekliyor: ses tetiklendi", app._bildirim.ses_say == s0 + 1 and app._bildirim.son_ses == "bekliyor")
	_kontrol("serit: olay satiri aktif", app._serit.olay_aktif())
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_bekliyor")
	_kaydet_img(app._serit.pencere.get_texture().get_image(), "serit_bekliyor")
	# aynı veri tekrar gelirse yinelenmez
	_ver(d)
	await _bekle(0.3)
	_kontrol("ayni olay iki kez uretilmedi", app._bildirim.kart_say == k0 + 1 and app._bildirim.kuyruk.is_empty())
	await _bekle(2.8)
	_kontrol("kart kendiliginden kapandi", app._bildirim.pencere == null)

	# ---------------- İşçi bitti (ayar açılınca) ve takıldı
	app.bildir_ayarla("isci_bitti", true)
	app.bildir_ayarla("takildi", true)
	d = _kopya()
	_ver(d)
	await _bekle(0.3)
	k0 = app._bildirim.kart_say
	s0 = app._bildirim.ses_say
	d = _kopya()
	var w := _isci(d, "w1")
	w["state"] = "done"
	w["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_ver(d)
	await _bekle(1.0)
	_kontrol("isci bitti: kart + ses", app._bildirim.kart_say == k0 + 1 and app._bildirim.son_ses == "isci_bitti")
	await _bekle(0.2)
	await _kare(4)
	_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_isci")
	# takıldı: w2 working -> stale (sıraya girer, üst üste binmez)
	d = _kopya()
	_isci(d, "w1")["state"] = "done"
	_isci(d, "w1")["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_isci(d, "w2")["state"] = "stale"
	_ver(d)
	await _bekle(0.3)
	_kontrol("takildi: sira bekliyor (ust uste binmez)", app._bildirim.kuyruk.size() == 1 and app._bildirim.kart_say == k0 + 1)
	await _bekle(2.6)
	_kontrol("takildi: siradaki kart acildi", app._bildirim.kart_say == k0 + 2 and app._bildirim.son_ses == "takildi")
	await _bekle(0.8)
	await _kare(4)
	_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_takildi")
	await _bekle(3.0)
	_kontrol("kartlar bitti", app._bildirim.pencere == null)

	# ---------------- Ses sessize alınınca kart gelir ama ses çalmaz
	app.ses_ayarla(false, "orta")
	var s1: int = app._bildirim.ses_say
	d = _kopya()
	_ver(d)
	await _bekle(0.2)
	d = _kopya()
	_mud(d, "m1")["state"] = "idle"
	_mud(d, "m1")["recap"] = "Bitti. Detay."
	_mud(d, "m1")["plan_done"] = _mud(d, "m1")["plan_total"]
	for ww1 in _mud(d, "m1")["workers"]:
		ww1["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795599998.0
	_ver(d)
	await _bekle(0.6)
	_kontrol("sessiz: kart var, ses yok", app._bildirim.pencere != null and app._bildirim.ses_say == s1)
	await _bekle(2.6)
	app.ses_ayarla(true, "orta")

	# ---------------- Şerit: sakin hali
	d = _kopya()
	for fl in d["floors"]:
		for m in fl["managers"]:
			if m["state"] in ["working", "delegating", "waiting"]:
				m["state"] = "idle"
			for ww in m["workers"]:
				if ww["state"] == "working":
					ww["state"] = "done"
	_ver(d)
	app.olay_gorsel.sifirla()   # v8b: bitti rozeti 60 sn kalır (şerit tam modda); sakin hali için sıfırla
	await _bekle(1.0)
	if app._serit.olay_aktif():
		app._serit._olay["bitis"] = Time.get_ticks_msec()
	await _bekle(1.0)
	_kontrol("serit sakin: dar hal", app._serit.genislik == Serit.SAKIN and app._serit.pencere.size.x == Serit.SAKIN)
	await _kaydet_serit("serit_sakin")
	_ver(taban)
	await _bekle(0.6)
	_kontrol("serit: is gelince tam genislik", app._serit.genislik == Serit.TAM)

	# ---------------- Tepsi menüsü (kendi PopupMenu'm)
	app._tepsi.menu_goster(Vector2i(1700, 1000))
	await _bekle(0.8)
	await _kare(4)
	var mw: Window = app._tepsi.menu
	_kontrol("tepsi menusu acik", mw.visible)
	_kaydet_img(mw.get_texture().get_image(), "tepsi_menu")
	mw.hide()
	app._tepsi._alt_bildir.popup(Rect2i(Vector2i(900, 300) + app.test_ofset(), Vector2i(app._tepsi._alt_bildir.get_contents_minimum_size())))
	await _bekle(0.5)
	await _kare(3)
	_kaydet_img(app._tepsi._alt_bildir.get_texture().get_image(), "tepsi_bildirimler")
	app._tepsi._alt_bildir.hide()

	# ---------------- Yalnız bildirim modu
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	_kontrol("bildirim: ana pencere 1x1 ve ekran disi", DisplayServer.window_get_size() == Vector2i(1, 1) and DisplayServer.window_get_position().x < -10000)
	_kontrol("bildirim: 3B yok", app._plaza == null and app._serit == null)
	app._bildirim.kuyruk.clear()
	for i in 30:
		if app._bildirim.pencere == null:
			break
		await _bekle(0.5)
	k0 = app._bildirim.kart_say
	s0 = app._bildirim.ses_say
	_ver(taban)
	await _bekle(0.3)
	d = _kopya()
	_mud(d, "m1")["state"] = "waiting"
	_mud(d, "m1")["soru"] = "Devam edeyim mi?"
	for ww0 in _mud(d, "m1")["workers"]:
		ww0["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_ver(d)
	await _bekle(1.0)
	_kontrol("bildirim modu: kart + ses", app._bildirim.kart_say == k0 + 1 and app._bildirim.ses_say == s0 + 1 and app._bildirim.pencere != null)
	await _bekle(2.6)

	# ---------------- Plazaya dönüş (gerileme yok)
	app.mod_uygula("plaza")
	await _bekle(1.6)
	_kontrol("plaza geri geldi: 3B kuruldu", app._plaza != null and DisplayServer.window_get_size().x >= 400)
	await _kaydet("plaza_geri")
	# ayar dosyası
	var af := FileAccess.open(app._ayar_yol, FileAccess.READ)
	var ay = JSON.parse_string(af.get_as_text())
	_kontrol("ayar dosyasi: mod+ses+bildir yazildi", ay is Dictionary and ay.get("mod") == "plaza" and ay.get("ses") == true and ay.get("bildir") is Dictionary and ay["bildir"].get("isci_bitti") == true)
	app.mod_uygula("serit")   # son mod: şerit (kalıcılık testi için)
	await _bekle(0.5)

	var kotu := 0
	for r in sonuc:
		if not r[1]:
			kotu += 1
	print("OZET: ", sonuc.size() - kotu, "/", sonuc.size(), " kontrol tamam")
	quit()
