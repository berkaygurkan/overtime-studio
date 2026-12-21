extends "res://scripts/uyg_menu.gd"
## Overtime (eski adı Ofis) v7 — masaüstü nesnesi: çerçevesiz şeffaf pencere + bina/ada şekilli tıklama bölgesi.
## Gezinme: Plaza → Kat (Ofis) → Detay. Salt okunur. Esc = geri. Sağ tık = menü.
## Sahne arayüzü (plaza/ofis): kur(d) veri_guncelle(d) aktif(b) hedef_at(p)->Dictionary vurgula(h) dugme_konum()->Vector2 kaydir(dir)
## Public: veri_ver(d) · kat_ac(key) · detay_ac(mid) · geri() · fare_hareket(p) · fare_tikla(p, buton) · menu_ac(p) · lejant_ac()
##         gorunum ("plaza" | "ofis" | "detay" | "puantaj" | "kariyer") · otomatik_konum · test (OFIS_TEST=1)
##         v8 B: puantaj_ac() · kariyer_ac(ad, tur) · yogunluk_zorla(seviye, gece) · konfeti_baslat() · csv_yolu(tarih) · mesai_esik_ayarla(sn)
## Katmanlar (v10.5): uyg_taban -> uyg_cizim -> uyg_gezinme -> uyg_diyalog -> uyg_menu -> bu dosya; giriş noktaları, girdi/fare, tepsi ayar uçları burada.

func _ready() -> void:
	get_viewport().transparent_bg = true
	test = OS.get_environment("OFIS_TEST") == "1"
	get_window().title = "Overtime"
	if not test:
		AyarTasi.ilk_acilis()   # Ofis -> Overtime: eski kullanıcı ayarları yeni klasöre kopyalanır
	if test:
		otomatik_konum = false
		_ayar_yol = "user://ofis_ayarlar_test.json"
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
			get_window().position = Vector2i(-6000, -6000)
	_ayar_yukle()
	if _dil_yaz_gerek and not test:
		_dil_dosyaya_yaz()
	AyarKaynak.kullanici_yolu = _ayar_yol   # v9.6: okuyucu/logo/tema kullanıcı katmanı da bu dosya
	Isimler.yukle(_ayar_yol)
	if OS.get_environment("OFIS_MOD") != "":
		mod = OS.get_environment("OFIS_MOD")
	if OS.get_environment("OFIS_YOGUNLUK") in Yogunluk.SEVIYELER:
		zorla_seviye = OS.get_environment("OFIS_YOGUNLUK")
	zorla_gece = OS.get_environment("OFIS_GECE") == "1"
	if _pg_norm(OS.get_environment("OFIS_PLAZA_GORUNUM")) in PLAZA_GORUNUMLER:
		plaza_gorunum = _pg_norm(OS.get_environment("OFIS_PLAZA_GORUNUM"))
	if OS.get_environment("OFIS_ORNEK") in ["1", "en"]:
		veri_kaynagi = func() -> Dictionary:
			var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json" if OS.get_environment("OFIS_ORNEK") == "en" else "res://tests/fixtures/ornek_model.json", FileAccess.READ)
			if f == null:
				push_warning("OFIS_ORNEK fikstürü bulunamadı; boş veri kullanılıyor.")
				return {"now": Time.get_unix_time_from_system(), "floors": []}
			var d = JSON.parse_string(f.get_as_text())
			return d if d is Dictionary else {"now": Time.get_unix_time_from_system(), "floors": []}
	elif not veri_kaynagi.is_valid():
		_okuyucu = CokluOkuyucu.new()
		veri_kaynagi = func() -> Dictionary: return _okuyucu.tara()
	_olaylar = Olaylar.new()
	yogunluk = Yogunluk.new()
	yogunluk.tz_sn = Puantaj.sistem_tz()
	if OS.get_environment("OFIS_PUANTAJ") == "1" or (not test and OS.get_environment("OFIS_PUANTAJ") != "0"):
		puantaj = Puantaj.new("", "user://puantaj_test_uyg" if test else "", _ayar_yol, _okuyucu)
		puantaj.hazir.connect(func(): yogunluk.rekor_ata(int(puantaj.bugun()["rekor_eszaman"]), puantaj.bugun_anahtar()))
		puantaj.hazir.connect(func(): _ekip_onb_t = -100.0; _ayin_onb_t = -100.0)
		puantaj.baslat()
	_bildirim = Bildirim.new()
	_bildirim.app = self
	add_child(_bildirim)
	_tepsi = Tepsi.new()
	oyun_profili = OyunProfili.new()
	oyun_profili.app = self
	oyun_profili.acik = oyun_profili_acik
	add_child(oyun_profili)
	_tepsi.app = self
	add_child(_tepsi)
	_hook = HookKopru.new()   # v10.4 E6
	_hook_acik = _hook_durum_oku()
	_geri_yol = GeriYol.new()
	_geri_yol.app = self
	add_child(_geri_yol)
	saat = _gercek_saat()
	_tm = Timer.new()
	_tm.wait_time = 2.0
	_tm.timeout.connect(_tara)
	add_child(_tm)
	_ada_tm = Timer.new()
	_ada_tm.wait_time = 0.06
	_ada_tm.timeout.connect(_ada_yokla)
	add_child(_ada_tm)
	_ekran_yol = OS.get_environment("OFIS_EKRAN")
	if _ekran_yol != "":
		var et := Timer.new()
		et.wait_time = 3.0
		et.timeout.connect(_ekran_al)
		add_child(et)
		et.start()
	mod_uygula(mod, true)
	gorev_gizle_baslat()
	oyun_profili.baslat()
	if _surum_gecis:
		_ayar_kaydet()   # v5 geçişi: hep üstte bir kez açıldı, sonrası kullanıcının seçimi

# ---------------------------------------------------------------- modlar
## Tepsi simgesi sol tık / çift tık: doğrudan plazaya dön (küçültülmüşse geri getir).
func plazaya_don() -> void:
	if mod != "plaza":
		_kucultuldu = false
		mod_uygula("plaza")
	elif _kucultuldu:
		_kucultuldu = false
		mod_uygula("plaza", false)
	elif DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
		if not _plaza_gorunur():
			mod_uygula("plaza", false)   # boyut 1x1 kalmışsa tam kurulum
		else:
			_one_getir()

func _ada_yokla() -> void:
	if not PlatformYol.mac() or DisplayServer.get_name() == "headless" or test:
		return
	var mp := _mac_pencere_nesnesi()
	if mp == null:
		return
	if bool(mp.call("ada_tiklandi_mi")):
		var hedef_mid := _ada_uyari_mid if _ada_uyari_aktif else ""
		_ada_uyari_temizle()
		plazaya_don.call_deferred()
		if hedef_mid != "" and not _mudur_bul(hedef_mid).is_empty():
			detay_ac.call_deferred(hedef_mid)
		return
	if _ada_uyari_aktif and bool(mp.call("ada_uyari_bitti_mi")):
		_ada_sonraki_uyari()

func serit_konum_kaydet(cx: int, y: int) -> void:
	serit_cx = cx
	serit_y = y
	if not test:
		_ayar_kaydet()

func ses_ayarla(acik: bool, duzey: String) -> void:
	ses_acik = acik
	ses_duzey = duzey
	_ayar_kaydet()

func ses_dene() -> void:
	if _bildirim != null:
		_bildirim.ses_cal("bitti")

func bildir_ayarla(tur: String, acik: bool) -> void:
	bildir[tur] = acik
	if tur == "gun_sonu" and puantaj != null:
		puantaj.gun_sonu_acik = acik   # Olaylar.gun_sonu_kontrol kapalıyken günü "bildirildi" işaretlemez
	_ayar_kaydet()

## v8 B4: Mesai eşiği (5 / 10 / 15 dk). Ayar dosyasına yazılır; Puantaj eşiği değişince dosyaları yeniden okur (iş parçacığında).
func mesai_esik_ayarla(sn: int) -> void:
	mesai_esik_sn = clampi(sn, 130, 3600)
	if puantaj != null:
		puantaj.esik_sn = float(mesai_esik_sn)
		puantaj.yeniden_hesapla()
	_ayar_kaydet()
	if _pano != null and gorunum == "puantaj":
		_pano.yenile()

## Tepsi menüsü "Şeritte token satırı": kullanıcı ayarına yazılır (kişisel katmana değil).
func serit_token_ayarla(a: bool) -> void:
	serit_token = a
	_stok_t = -100.0
	_ayar_kaydet()
	yogunluk_uygula()

## v10a tepsi "Tam ekranda yalnız bildirim (oyun/film)".
func oyun_profili_ayarla(a: bool) -> void:
	oyun_profili_acik = a
	if oyun_profili != null:
		oyun_profili.ayarla(a)
	_ayar_kaydet()

## Tepsi menüsü "Görev çubuğunda göster": goster=true -> gözcü durur, Godot pencere stilini yeniden kurar (APPWINDOW döner).
func gorev_cubugu_ayarla(goster: bool) -> void:
	gorev_cubugunda_gizle = not goster
	if goster:
		gorev_gizle_durdur()
		if DisplayServer.get_name() != "headless":
			var nf := DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, not nf)   # stil yeniden hesaplanır
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, nf)
	else:
		gorev_gizle_baslat()
	_ayar_kaydet()

func kart_konum_ayarla(k: String) -> void:
	kart_konum = k
	_ayar_kaydet()

func hep_ustte_ayarla(v: bool) -> void:
	hep_ustte = v
	if hep_ustte and masaustu_widget:
		masaustu_widget = false
		_masaustu_pencere_uygula()
	if DisplayServer.get_name() != "headless" and _ust_uygula_mi() and mod == "plaza":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte and not masaustu_widget)
	_ayar_kaydet()
	if _ust != null:
		_ust.queue_redraw()

func masaustu_widget_ayarla(v: bool) -> void:
	masaustu_widget = v and PlatformYol.mac()
	if masaustu_widget:
		hep_ustte = false
		odak_birak()
		if mod != "plaza":
			mod_uygula("plaza")
		elif DisplayServer.get_name() != "headless" and _ust_uygula_mi():
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
			_masaustu_pencere_uygula()
	else:
		_masaustu_pencere_uygula()
		if DisplayServer.get_name() != "headless" and _ust_uygula_mi() and mod == "plaza":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte)
			_one_getir()
	_ayar_kaydet() if not test else null
	if _ust != null:
		_ust.queue_redraw()
	_poli_iste()

# ---------------------------------------------------------------- veri
func _process(delta: float) -> void:
	_kare += 1
	if test and _kare <= 12 and DisplayServer.get_name() != "headless":
		get_window().position = Vector2i(-6000, -6000)
	if _poli_say > 0:
		_poli_say -= 1
		if _poli_say == 0:
			_poligon_hesapla()
	if _hook_acik:   # v10.4 E6: kapalıyken 0 maliyet; açıkken 1 sn'de bir yalnız dizin listesi
		_hook_t += delta
		if _hook_t >= 1.0:
			_hook_t = 0.0
			_hook_yokla()
	_saat_kontrol += delta
	if _saat_kontrol >= 30.0:
		_saat_kontrol = 0.0
		var s := _gercek_saat()
		if absf(s - saat) >= 1.0 / 60.0 - 0.0001:
			saat_degistir(s)
	if _dugme_goster > 0.0:
		_dugme_goster -= delta
		if _dugme_goster <= 0.0:
			if _plaza != null and _plaza.has_method("ok_ust_yenile"):
				_plaza.call("ok_ust_yenile")
			_ust.queue_redraw()
			_poli_iste()

# ---------------------------------------------------------------- gezinme
## v10.4 E7: tanılama metni (kişisel veri yok; Tanilama.metin). Pano yalnız kullanıcı tıklamasıyla yazılır; OFIS_TEST'te pano YOK, yalnız metin üretilir.
func tanilama_metni() -> String:
	return Tanilama.metin(_veri, {"surum": Tanilama.UYGULAMA_SURUMU, "mod": mod, "plaza_gorunum": plaza_gorunum, "dil": Dil.kod})

func tanilama_kopyala() -> String:
	var m := tanilama_metni()
	if OS.get_environment("OFIS_TEST") != "1":
		DisplayServer.clipboard_set(m)
	return m

## v10.2b detay kartı yardımcıları: müdürün üstü ({m, kat}; kat yalnız üst başka kattaysa dolu) ve doğrudan alt oturumları ([{m, kat}], tüm katlardan).
func zincir_ust(m: Dictionary) -> Dictionary:
	var um_id := String(m.get("ust_mid", ""))
	if um_id == "":
		return {}
	var um := _mudur_bul(um_id)
	if um.is_empty():
		return {}
	var kat := ""
	var uk := _kat_key_of(um_id, "")
	if uk != _kat_key_of(String(m.get("id", "")), ""):
		kat = String(_floor_bul(uk).get("name", ""))
	return {"m": um, "kat": kat}

func zincir_cocuklar(m: Dictionary) -> Array:
	var out: Array = []
	var lid := String(m.get("local_id", ""))
	if lid == "":
		return out
	var own := _kat_key_of(String(m.get("id", "")), "")
	for f in _veri.get("floors", []):
		var ad := "" if String(f.get("key", "")) == own else String(f.get("name", ""))
		for c in Zincir.cocuklar(f, lid):
			out.append({"m": c, "kat": ad})
	return out

func kat_key_of(mid: String) -> String:
	return _kat_key_of(mid, "")

## v10.4 (hata 3): çıkışta (kapat, --quit-after, pencere kapatma) arka iş parçacıkları betikler boşaltılmadan önce durdurulur/beklenir.
func _exit_tree() -> void:
	if puantaj != null:
		puantaj.kapat()
	if _okuyucu != null:
		_okuyucu.kapat()
	if _tarama_gorev >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarama_gorev)
		_tarama_gorev = -1
	if _mac_pencere != null:
		_mac_pencere.call("ada_gizle")
		_mac_pencere.free()
		_mac_pencere = null

# ---------------------------------------------------------------- girdi
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _kucultuldu and mod == "plaza" and not test:
		plazaya_don.call_deferred()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not _diyalog_acik()):
		odak_birak()   # v9.6.1: başka uygulamaya geçildi -> önce odaksız (sonraki bayrak değişimleri SWP_NOACTIVATE ile)
		ust_koru()
	if what == NOTIFICATION_WM_MOUSE_EXIT and mod == "serit" and _serit != null:
		_serit.fare_ustunde(false)
		_serit.plaza_hover(false)
	if what == NOTIFICATION_WM_MOUSE_ENTER and mod == "serit" and _serit != null:
		_serit.fare_ustunde(true)
	if what == NOTIFICATION_WM_MOUSE_EXIT and mod == "plaza" and _plaza != null:
		_dugme_goster = 0.7
		_hedef = {}
		_sahne().vurgula({})
		_ust.queue_redraw()
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _input(ev: InputEvent) -> void:
	if mod == "serit" and _serit != null:
		_serit.giris(ev)
		return
	if mod != "plaza" or _plaza == null:
		return
	if ev is InputEventMouseMotion:
		if _kz != null and _kz.aktif():
			fare_surukle(ev.position)
		elif _bas_basili:
			_surukle_hareket(DisplayServer.mouse_get_position(), ev.position)
		else:
			fare_hareket(ev.position)
	elif ev is InputEventMouseButton:
		if ev.pressed:
			odak_al()   # v9.6.1: kullanıcı plazaya tıkladı -> artık odak alabilir (klavye: Esc, oklar)
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				fare_bas(ev.position)
			else:
				fare_birak(ev.position)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			fare_tikla(ev.position, MOUSE_BUTTON_RIGHT)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			fare_tekerlek(-1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fare_tekerlek(1)
	elif ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_ESCAPE:
			if not ev.echo:
				esc()
		elif gorunum == "duzenle" and _duzenle != null and _duzenle.has_method("tus") and _duzenle.call("tus", ev):
			_ust.queue_redraw()
		else:
			tus(ev.keycode)

# ---------------------------------------------------------------- kaydırma (çubuk, sürükleme, tuşlar)
func _kaydirici_duzen() -> void:
	if gorunum == "plaza":
		_plaza._kay_esle()
	elif gorunum == "ofis":
		_ofis._satirlari_hesapla()   # detay / puantaj / kariyer: düzen kendi çiziminde güncellenir

## Sol tuş basışı. Çubuk hemen işlenir; kaydırılabilir bölgede basış, sürüklenmezse BIRAKINCA tıklama sayılır.
## (fare_tikla doğrudan çağrıldığında eski anlık davranış korunur.)
func fare_bas(p: Vector2) -> void:
	_mouse = p
	var h_bosver: bool = gorunum == "detay" and String(_detay.hedef_at(p).get("tip", "")) == "bosver"
	if _gecis or _menu_acik or _lejant_acik or _hosgeldin_acik or _dugme_at(p) != "" or (gorunum != "plaza" and _geri_r.has_point(p)) or h_bosver or _duzenle_dugme_at(p):
		fare_tikla(p, MOUSE_BUTTON_LEFT)
		return
	var kz := kaydirici()
	if kz != null:
		_kaydirici_duzen()
		var r := kz.bas(p)
		if r == 1:
			_kz = kz
			_tik_bekle = false
			_hedef = {}
			_ust.queue_redraw()
			return
		if r == 2:
			if gorunum == "plaza" and _plaza.hedef_at(p).is_empty():
				kz.birak()   # boş yerden sürükleme = pencereyi taşı
			else:
				_kz = kz
				_tik_bekle = true
				_tik_nokta = p
				return
	fare_tikla(p, MOUSE_BUTTON_LEFT)

func fare_surukle(p: Vector2) -> void:
	_mouse = p
	if _kz != null and _kz.hareket(p):
		_hedef = {}
		if gorunum != "detay":
			_sahne().vurgula({})
		_ust.queue_redraw()
		_poli_iste()

func fare_birak(p: Vector2) -> void:
	if _kz != null:
		var surukle_oldu := _kz.birak()
		var bekle := _tik_bekle
		_kz = null
		_tik_bekle = false
		_poli_iste()
		if bekle and not surukle_oldu:
			fare_tikla(_tik_nokta, MOUSE_BUTTON_LEFT)
			_bas_birak()
		return
	_bas_birak()

## Klavye: ↑/↓/PgUp/PgDn/Home/End aktif kaydırıcıyı oynatır.
func tus(k: int) -> bool:
	if _menu_acik or _lejant_acik or _hosgeldin_acik or _plaza == null or _gecis:
		return false
	var kz := kaydirici()
	if kz == null:
		return false
	_kaydirici_duzen()
	if kz.tus(k):
		_hedef = {}
		_ust.queue_redraw()
		fare_hareket(_mouse)
		_poli_iste()
		return true
	return false

func esc() -> void:
	if _menu_acik:
		_menu_acik = false
		_ust.queue_redraw()
		_poli_iste()
	elif _hosgeldin_acik:
		hosgeldin_kapat()
	elif _lejant_acik:
		lejant_kapat()
	else:
		geri()

func fare_tekerlek(dir: int) -> void:
	var kg := _kart_gor()
	if kg != null:
		kg.kaydir(dir)
		_poli_iste()
	else:
		_sahne().kaydir(dir)
		_hedef = {}
		fare_hareket(_mouse)
		_poli_iste()

func fare_tikla(p: Vector2, buton: int) -> void:
	_mouse = p
	if _gecis:
		return
	if _hosgeldin_acik:   # kartın arkasına tıklama kartı kapatmaz: yalnız düğmeler / Esc
		if buton == MOUSE_BUTTON_LEFT:
			if _hg_tamam_r.has_point(p):
				hosgeldin_kapat()
			elif _hg_lejant_r.has_point(p):
				hosgeldin_kapat()
				lejant_ac()
		return
	if buton == MOUSE_BUTTON_RIGHT:
		menu_ac(p)
		return
	if _menu_acik:
		var secilen := -1
		for i in _menu_ogeler.size():
			if (_menu_ogeler[i]["rect"] as Rect2).has_point(p):
				secilen = i
		if secilen >= 0 and _menu_ogeler[secilen].get("baslik", false):
			return   # başlık satırı: tıklanmaz, menü açık kalır
		_menu_acik = false
		_ust.queue_redraw()
		_poli_iste()
		if secilen >= 0:
			_menu_calistir(String(_menu_ogeler[secilen]["eylem"]))
		return
	if _lejant_acik:
		lejant_kapat()
		return
	var d := _dugme_at(p)
	if d != "":
		match d:
			"serit": mod_uygula("serit")
			"bildirim": mod_uygula("bildirim")
			"puantaj": puantaj_ac()
			"ekip": ekip_agaci_ac()
			"x": kapat()
			"min":
				if DisplayServer.get_name() != "headless":
					if PlatformYol.mac():
						_kucult()
					else:
						get_window().mode = Window.MODE_MINIMIZED
			"pin": _ustte_degistir()
		return
	if gorunum != "plaza" and _geri_r.has_point(p):
		geri()
		return
	if _duzenle_dugme_at(p):
		duzenle_ac(_kat_key)
		return
	if gorunum == "duzenle" and _duzenle != null and _duzenle.has_method("fare_tikla") and _duzenle.call("fare_tikla", p):
		_ust.queue_redraw()
		return
	var h: Dictionary = _kart_gor().hedef_at(p) if _kart_gor() != null else _sahne().hedef_at(p)
	if h.is_empty():
		_bas_basili = true
		_bas_nokta = p
		_bas_ekran = DisplayServer.mouse_get_position()
		_bas_pencere = DisplayServer.window_get_position() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
		_suruklendi = false
		return
	_hedef_calistir(h)

func _hedef_calistir(h: Dictionary) -> void:
	if h.is_empty():
		return
	match String(h.get("tip", "")):
		"kisi":
			if gorunum == "detay":
				return
			if gorunum == "plaza":
				_kat_key = _kat_key_of(String(h.get("mid", "")), String(h.get("kat_key", "")))
				_ofis_kirli = true
			detay_ac(String(h.get("mid", "")))
		"kat":
			kat_ac(String(h.get("kat_key", "")))
		"ok":
			_plaza.kaydir(int(h.get("yon", 0)))
			_hedef = {}
			_poli_iste()
		"kart":
			detay_ac(String(h.get("mid", "")))
		"arsiv":
			_ofis.arsiv_degistir()
			_poli_iste()
		"geri":
			geri()
		"detay_kapat":
			geri()
		"bosver":
			bosver(_mid)
		"cevap_chip":   # v9.4.1: kullanıcı isteği -> seçenek yalnız oturumu açar, yazı yazmaz (düğmeye Claude içinde kendisi basar)
			claude_gonder(_mid, "")
		"cevap_yaz":
			cevap_ac(_mid)
		"oturum_ac":
			claude_gonder(_mid, "")
		"sekme":
			_pano.sekme_ayarla(int(h.get("idx", 0)))
			_ust.queue_redraw()
		"csv":
			_pano.csv_kaydet()
		"calisan", "isci", "kariyer_link":
			kariyer_ac(String(h.get("ad", "")), String(h.get("tur", "isci")))
		"puantaj":
			puantaj_ac()
		"ust", "alt", "ekip_dugum":   # v10.2b: zincirde üst / alt oturum / ağaç düğümü -> o oturumun detayı
			detay_ac(String(h.get("mid", "")))
		"ekip":
			ekip_agaci_ac(String(h.get("kat_key", "")))
		"ekip_arsiv":
			_ekip.arsiv_ac()
			_poli_iste()
		"ekip_arsiv_geri":
			_ekip.arsiv_kapat()
			_poli_iste()
		"brifing":
			brifing_ac(String(h.get("kat_key", "")))

func _surukle_hareket(ekran: Vector2i, p: Vector2) -> void:
	if not _suruklendi and (p - _bas_nokta).length() < ESIK and (Vector2(ekran - _bas_ekran)).length() < ESIK * olcek:
		return
	_suruklendi = true
	if DisplayServer.get_name() != "headless":
		get_window().position = _bas_pencere + (ekran - _bas_ekran)

func _bas_birak() -> void:
	if _bas_basili and _suruklendi:
		if not test:
			_ayar_kaydet()
	_bas_basili = false
	_suruklendi = false
