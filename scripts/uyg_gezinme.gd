extends "res://scripts/uyg_cizim.gd"
## Uygulama katmanı 3/6: modlar (plaza/şerit/bildirim), veri_ver/tarama, gezinme (kat/detay/kartlar), hoş geldin aç/kapat, fare hover.

# ---------------------------------------------------------------- modlar
func _sahneleri_kur() -> void:
	_plaza = Control.new()
	_plaza.set_script(load("res://scripts/sahne_plaza.gd"))
	_ofis = Control.new()
	_ofis.set_script(load("res://scripts/sahne_ofis.gd"))
	_detay = Control.new()
	_detay.set_script(load("res://scripts/detay.gd"))
	_pano = PuantajPano.new()
	_pano.app = self
	_kariyer = KariyerKarti.new()
	_kariyer.app = self
	_ekip = EkipAgaci.new()
	_ekip.app = self
	_brifing = BrifingKarti.new()
	_brifing.app = self
	_detay.set("app", self)
	_duzenle = null
	if ResourceLoader.exists("res://scripts/ofis_duzenle.gd"):   # v9.6: başka işçi yazıyor; yoksa/derlenmiyorsa bağlantı sessizce pasif
		var dsc = load("res://scripts/ofis_duzenle.gd")
		if dsc != null and dsc.can_instantiate():
			_duzenle = Control.new()
			_duzenle.set_script(dsc)
			_duzenle.set("app", self)
	_ust = Control.new()
	_ust.size = Vector2(W, H)
	_ust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ust.draw.connect(_ust_ciz)
	_plaza.og = olay_gorsel
	_ofis.set("og", olay_gorsel)   # v10.7: ofis listesinde bekleyen kartın yanıp sönen çerçevesi
	_plaza.app = self
	_plaza.gorunum_tipi = plaza_gorunum
	for n in [_plaza, _ofis, _detay, _pano, _kariyer, _ekip, _brifing, _duzenle, _ust]:
		if n != null:
			add_child(n)
	if _duzenle != null:
		_duzenle.visible = false
	_ofis.animasyon = false
	_detay.visible = false
	_pano.visible = false
	_kariyer.visible = false
	_ekip.visible = false
	_brifing.visible = false
	_ofis.visible = false
	_plaza.saat = saat
	_ofis.saat = saat
	yogunluk_uygula()
	gorunum = "plaza"
	_imza = "#ilk"
	_plaza_kirli = true
	_ofis_kirli = true
	_hedef = {}
	_gecis = false
	modulate.a = 1.0

## 3B sahneleri tamamen serbest bırak (şerit ve bildirim modlarında yalnız 2B çizim kalır).
func _sahneleri_birak() -> void:
	for n in [_plaza, _ofis, _detay, _pano, _kariyer, _ekip, _brifing, _duzenle, _ust]:
		if n != null and is_instance_valid(n):
			remove_child(n)
			n.queue_free()
	_plaza = null
	_ofis = null
	_detay = null
	_pano = null
	_kariyer = null
	_ekip = null
	_brifing = null
	_duzenle = null
	_ust = null
	_hedef = {}
	_menu_acik = false
	_lejant_acik = false
	_poli = PackedVector2Array()

func mod_uygula(m: String, ilk := false, otomatik := false) -> void:
	# v10a: otomatik = oyun/film profili geçişi: odak çağrısı (_one_getir), onay kartı ve dönüş hapı YOK. Elle geçiş profili bırakır.
	if not otomatik and not ilk and oyun_profili != null:
		oyun_profili.kullanici_degistirdi()
	# Aynı mod: yalnız plazada, pencere gerçekten görünür değilse (1x1 / ekran dışı kalmışsa) yine uygula; görünürse öne getir.
	if not ilk and m == mod and (m != "plaza" or _plaza_gorunur()):
		if m == "plaza" and not otomatik:
			_one_getir()
		return
	if not m in ["plaza", "serit", "bildirim"]:
		m = "plaza"
	var eski := mod
	if not ilk and eski == "plaza" and not _kucultuldu and _plaza_gorunur() and DisplayServer.get_name() != "headless":
		_kayit_konum = DisplayServer.window_get_position()
		_konum_var = true
	if PlatformYol.mac() and eski != m and _bildirim != null:
		_bildirim.temizle()
	mod = m
	if m == "plaza":
		_kucultuldu = false
	var headless := DisplayServer.get_name() == "headless"
	if otomatik and m != "plaza" and not headless:
		# v9.6.1: oyun öne geldi -> ağır sahne temizliğinden ÖNCE hep üstte kalksın ve pencere ekrandan çekilsin
		# (DXGI tam ekran oyun üstte TOPMOST pencere görürse tam ekrana dönemeyebilir). Odak/aktivasyon yok.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)   # ÖNCE odaksız: Godot bayrak değişiminde odaksız pencereye SWP_NOACTIVATE verir
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
		DisplayServer.window_set_position(Vector2i(-32000, -32000))
	if m == "plaza":
		_serit_birak()
		if not headless:
			_mac_pencere_gizle(false)
		if _plaza == null:
			_sahneleri_kur()
		set_process(true)
		custom_minimum_size = Vector2(W, H)
		size = Vector2(W, H)
		if not headless:
			var win := get_window()
			win.min_size = Vector2i(64, 64)
			win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
			win.content_scale_size = Vector2i(W, H)
			win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
			win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
			# v9.6.1: plaza VARSAYILAN odaksız (aktif olmayan) pencere: Godot odaklanabilir pencerede bayrak değişiminde (hep üstte, odak)
			# SetWindowPos'u SWP_NOACTIVATE OLMADAN çağırır -> kendiliğinden yapılan her değişiklik oyundan odak çalabilirdi.
			# Odaksız pencere tıklama alır (şerit tutamağı gibi); kullanıcı plazaya tıklayınca odak_al(), başka uygulamaya geçince yine odaksız.
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		_pencere_ayarla()
		if not ilk and not otomatik:
			_one_getir()    # kullanıcı plazayı açıkça seçti (tepsi/menü/hap/şerit düğmesi)
		_mac_pencere_temizle.call_deferred()
		_tm.wait_time = 2.0
		_tara()
		if ilk:
			if OS.get_environment("OFIS_ILK_KAT") != "" and (_veri.get("floors", []) as Array).size() > 0:
				kat_ac(String(_veri["floors"][0].get("key", "")))
			if _hosgeldin_gerek():   # v9.6: ilk açılışta otomatik lejantın yerini hoş geldin kartı alır
				get_tree().create_timer(1.2).timeout.connect(func(): if not hosgeldin_goruldu and mod == "plaza": hosgeldin_ac())
			elif not lejant_goruldu and not test:
				get_tree().create_timer(1.2).timeout.connect(func(): if not lejant_goruldu and mod == "plaza": lejant_ac())
		_poli_iste()
	else:
		set_process(false)
		if m == "bildirim" and not headless:
			_mac_pencere_gizle(true)
			if masaustu_widget:
				var mp0 := _mac_pencere_nesnesi()
				if mp0 != null:
					mp0.call("masaustu_modu", false)
			DisplayServer.window_set_position(Vector2i(-32000, -32000))
		if not headless:
			# pencere küçülmeden önce ölçekleme kapatılır: aksi halde 87x28 / 1x1 pencerede dönüşüm tekil olur (affine_invert det == 0)
			var sw := get_window()
			sw.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			sw.content_scale_size = Vector2i.ZERO
			sw.min_size = Vector2i(0, 0)
		_sahneleri_birak()
		custom_minimum_size = Vector2.ZERO
		if m == "serit":
			if not headless:
				_mac_pencere_gizle(false)
			size = Vector2(Serit.TAM, Serit.YUK)
			if _serit == null:
				_serit = Serit.new()
				_serit.app = self
				_serit.og = olay_gorsel
				_serit.test = test
				if headless:
					add_child(_serit)
				else:
					var w := Window.new()
					w.visible = false
					w.title = "Overtime şerit"   # dil: yok (iç ad: görev çubuğu gözcüsü "Overtime" önekini arar)
					w.min_size = Vector2i(0, 0)
					w.size = Vector2i(Serit.TAM, Serit.YUK)
					w.borderless = true
					w.unresizable = true
					w.transparent = true
					w.transparent_bg = true
					w.always_on_top = not test
					w.unfocusable = true
					w.exclusive = false
					w.mouse_passthrough = true   # hap tamamen tıklama geçirir; yalnız tutamak (ana pencere) tıklanır
					w.add_child(_serit)
					_serit.pencere = w
					get_tree().root.add_child.call_deferred(w)   # _ready sırasında kök meşgul olabilir
					_serit_pencere = w
				_serit.veri_ver(_veri)
			_serit.pencere_kur.call_deferred(serit_cx, serit_y, test_ofset())
		else:
			size = Vector2(Serit.TAM, Serit.YUK)
			_serit_birak()
			if not headless:
				_pencere_sakla()
		_tm.wait_time = 3.0
		_tara()
	_uyku_ayarla()
	yogunluk_uygula()
	if PlatformYol.mac():
		_ada_esitle(m == "bildirim" and not ilk and not otomatik)
	if _geri_yol != null:
		# macOS'ta sağ alt köşe animasyonu/kartı kapalıdır (dönüş notch adasından ve menü çubuğundan yapılır).
		_geri_yol.etkin = not PlatformYol.mac()
		# v10a: profil (tam ekran) bildirim modunda sıcak köşe/hap/onay kartı yok (oyunda fare köşede durabilir)
		_geri_yol.mod_degisti("plaza" if (otomatik and m == "bildirim") else m)
		if m == "bildirim" and not otomatik and not PlatformYol.mac():
			if ilk:
				_geri_yol.hap_goster()      # açılışta bildirim modu: ilk 5 sn dönüş hapı kendiliğinden görünür
			else:
				_geri_yol.kart_goster()     # mod geçişinde onay kartı (6 sn)
	_tm.start()
	if not ilk:
		_ayar_kaydet()

## macOS: çerçevesiz pencere MODE_MINIMIZED desteklemediğinden küçültme binayı gizler,
## bildirim kartlarını ve menü çubuğu/notch adası geri dönüşünü etkinleştirir.
func _kucult() -> void:
	if mod != "plaza" or _kucultuldu:
		return
	if DisplayServer.get_name() != "headless" and _plaza_gorunur():
		_kayit_konum = DisplayServer.window_get_position()
		_konum_var = true
	_kucultuldu = true
	_menu_acik = false
	_hedef = {}
	set_process(false)
	if _plaza != null:
		_plaza.aktif(false)
	if _ofis != null:
		_ofis.aktif(false)
	if DisplayServer.get_name() != "headless":
		_mac_pencere_gizle(true)
		if masaustu_widget:
			var mp_k := _mac_pencere_nesnesi()
			if mp_k != null:
				mp_k.call("masaustu_modu", false)
		DisplayServer.window_set_position(Vector2i(-32000, -32000))
		var sw := get_window()
		sw.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		sw.content_scale_size = Vector2i.ZERO
		sw.min_size = Vector2i(0, 0)
		_pencere_sakla()
	if _geri_yol != null:
		_geri_yol.etkin = not PlatformYol.mac()
		_geri_yol.mod_degisti("bildirim")
	_ada_esitle(true)

## Plazayı öne getir: ALWAYS_ON_TOP aç-kapa (ön plan hakkı gerekmez) + ön plana al.
## YALNIZ kullanıcı plazayı açıkça seçtiğinde çağrılır (tepsi, menü, hap). Veri yenilemesi ve olaylar ASLA çağırmaz (odak çalmaz).
func _one_getir() -> void:
	one_getir_say += 1   # test sayacı (testte gerçek çağrı yapılmaz)
	if DisplayServer.get_name() == "headless" or test:
		return
	if masaustu_widget:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
		_masaustu_pencere_uygula()
		return
	odak_al()   # kullanıcı plazayı seçti: odaklanabilir olsun (v9.6.1)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte)
	DisplayServer.window_move_to_foreground()
	var mp := _mac_pencere_nesnesi()
	if mp != null:
		mp.call("one_getir")

var one_getir_say := 0

var _kart_tm: Timer = null
## Boşta uyku süresi (low processor mode): Windows/Linux'ta plaza 33 ms, şerit 100 ms, animasyon 16 ms; macOS'ta plaza/şerit 16 ms, animasyon 8 ms; bildirim tümünde 250 ms.
var _hizli_say := 0

func hizli(a: bool) -> void:
	_hizli_say = maxi(0, _hizli_say + (1 if a else -1))
	_uyku_ayarla()

func _uyku_ayarla() -> void:
	if PlatformYol.mac():
		var bosta_mac := 250000 if mod == "bildirim" else 16000
		OS.low_processor_usage_mode_sleep_usec = 8000 if _hizli_say > 0 else bosta_mac
		return
	var bosta := 33000
	if mod == "serit":
		bosta = 100000
	elif mod == "bildirim":
		bosta = 250000
	OS.low_processor_usage_mode_sleep_usec = 16000 if _hizli_say > 0 else bosta

## Yalnız bildirim modu: ana pencere kullanıcıya görünmez. Godot ana pencerenin visible'ını değiştirmeye izin vermez;
## 1×1 piksel, ekran dışı, odaksız (NOACTIVATE: görev çubuğunda da düğmesi olmaz) pencereye indirilir.
func _pencere_sakla() -> void:
	var win := get_window()
	win.min_size = Vector2i(0, 0)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
	win.size = Vector2i(1, 1)
	if _mac_mi():
		# macOS: LSUIElement ile alt panel olmadan; küçük offscreen pencere bildirim modunu korur.
		win.mode = Window.MODE_WINDOWED
		win.position = Vector2i(-32000, -32000)
	else:
		win.position = Vector2i(-32000, -32000)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array())

func _serit_birak() -> void:
	if _serit_pencere != null and is_instance_valid(_serit_pencere):
		_serit_pencere.queue_free()
	elif _serit != null and is_instance_valid(_serit):
		_serit.queue_free()
	_serit_pencere = null
	_serit = null

## v8b: görev çubuğu / alt-tab gizleme gözcüsü (tools/gorev_gizle/gorev_gizle.cs -> gorev_gizle.exe).
## Bulma sırası: Overtime.exe ile aynı klasör, sonra proje tools/gorev_gizle/. Bulunamazsa sessizce devam. OS.create_process (BLOKLAMAZ; OS.execute kilitlenir).
func _gozcu_bul() -> String:
	var ek := OS.get_environment("OFIS_GOZCU_EXE")   # v9c: yalnız ölçüm (eski/yeni gözcü karşılaştırması)
	if ek != "" and FileAccess.file_exists(ek):
		return ek
	var adaylar := [OS.get_executable_path().get_base_dir().path_join("gorev_gizle.exe"),
			ProjectSettings.globalize_path("res://tools/gorev_gizle/gorev_gizle.exe")]
	for a in adaylar:
		if FileAccess.file_exists(a):
			return a
	return ""

func gorev_gizle_baslat() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("OFIS_GOREV_GIZLE") == "0":
		return
	if PlatformYol.mac():
		var mp := _mac_pencere_nesnesi()
		if mp != null:
			mp.call("dock_gizle", gorev_cubugunda_gizle)
		return
	if OS.get_name() != "Windows" or not gorev_cubugunda_gizle or gozcu_pid > 0:
		return
	gozcu_yolu = _gozcu_bul()
	if gozcu_yolu == "":
		return
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	gozcu_pid = OS.create_process(gozcu_yolu, [str(hwnd), str(OS.get_process_id())])

func gorev_gizle_durdur() -> void:
	if PlatformYol.mac():
		var mp := _mac_pencere_nesnesi()
		if mp != null:
			mp.call("dock_gizle", false)
		return
	if gozcu_pid > 0:
		OS.kill(gozcu_pid)
	gozcu_pid = -1

## "Hep üstte" bayrağı odak kaybında ya da başka bir nedenle düşerse geri koy (plaza modu).
## v9.6.1 odak güvenliği. Plaza varsayılan odaksız (WS_EX_NOACTIVATE benzeri; tıklama alır). Yalnız KULLANICI plazaya tıklayınca ya da
## plazayı açıkça seçince (_one_getir) odaklanabilir olur; uygulama odağı kaybedince yine odaksız. Test modunda hep odaksız.
var odak_al_say := 0   ## test sayacı
func odak_al() -> void:
	if DisplayServer.get_name() == "headless" or test or mod != "plaza" or masaustu_widget:
		return
	if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS):
		odak_al_say += 1
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)

func odak_birak() -> void:
	if DisplayServer.get_name() == "headless" or mod != "plaza":
		return
	if not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)

func ust_koru() -> bool:
	if DisplayServer.get_name() == "headless" or mod != "plaza" or not hep_ustte or masaustu_widget or not _ust_uygula_mi():
		return false
	if not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
		return true
	return false

# ---------------------------------------------------------------- ayar / pencere
## v10: arayüz dili. YALNIZ kullanıcı tıklamasıyla çağrılır (tepsi / sağ tık menüsü; veri turu ya da olay asla); pencere bayraklarına dokunmaz (v9.6.1).
## Yeniden başlatma gerekmez: Dil.surum değişir, plaza/ofis yeniden kurulur, açık kart görünümleri ve şerit yeniden çizilir, tepsi menüsü her açılışta yeniden kurulur.
func dil_ayarla(kod: String) -> void:
	if not kod in Dil.DILLER:
		return
	dil_ayar = kod
	Dil.ayarla(kod)
	dil_degisti_say += 1
	_ayar_kaydet()
	if _tepsi != null:
		_tepsi.dil_yenile()
	_menu_acik = false
	_hedef = {}
	ofis_yenile()   # _tara -> veri_ver: Dil.surum değişti -> plaza + ofis yeniden kurulur, şerit verisi tazelenir
	if _serit != null:
		_serit.queue_redraw()
	if gorunum == "puantaj" and _pano != null:
		_pano.yenile()
	elif gorunum == "kariyer" and _kariyer != null:
		_kariyer.guncelle()
	for c in [_detay, _pano, _kariyer, _ekip, _brifing, _duzenle]:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	if _ust != null:
		_ust.queue_redraw()
	_poli_iste()

# ---------------------------------------------------------------- veri
func _tara() -> void:
	ust_koru()
	if puantaj != null:
		if puantaj.isle():
			if _pano != null and gorunum == "puantaj":
				_pano.yenile()
			elif _kariyer != null and gorunum == "kariyer":
				_kariyer.guncelle()
		# Ilk tarama bitti + Isimler canlı katlara ad atadı: günlük kayıtlarda "<Şirket> müdürü" kalmasın diye bir kez yeniden hesap
		if _yeniden_hesap_bekle and puantaj.hazir_mi and _ilk_veri and puantaj.yeniden_hesapla():
			_yeniden_hesap_bekle = false
			_yeniden_hesap_say += 1
	if veri_kaynagi.is_valid():
		if _tarama_gorev >= 0:
			return   # ilk tarama iş parçacığında sürüyor
		# v9.5: İLK tarama (soğuk disk önbelleğinde ~10 sn sürebilir) iş parçacığında: pencere donmaz. Sonraki turlar önbellekli (~50 ms), ana iş parçacığında.
		# İlk taramada ana iş parçacığı okuyucuya dokunmaz (_tarama_gorev >= 0 iken tara çağrılmaz). Testte eşzamanlı kalır.
		if _okuyucu != null and not _ilk_veri and not test and DisplayServer.get_name() != "headless":
			_tarama_gorev = WorkerThreadPool.add_task(func():
				_tarama_sonuc = _okuyucu.tara()
				_ilk_tarama_bitti.call_deferred())
			return
		_veri_uygula(veri_kaynagi.call())

func _ilk_tarama_bitti() -> void:
	if _tarama_gorev < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tarama_gorev)
	_tarama_gorev = -1
	var d := _tarama_sonuc
	_tarama_sonuc = {}
	_veri_uygula(d)

func _veri_uygula(d: Dictionary) -> void:
	_hata_metni = String(d.get("error", d.get("hata", "")))
	if _plaza != null:
		_plaza.hata_metni = _hata_metni
	veri_ver(d)
	if PlatformYol.mac():
		_ada_esitle(false)

## Bekleyen müdürü "Bitti" yap: cevap gerekmiyor. Kayıt, o anki last_active ile tutulur.
func bosver(mid: String) -> void:
	var m := _mudur_bul(mid)
	if m.is_empty():
		return
	bosverilen[mid] = float(m.get("last_active", 0.0))
	_ayar_kaydet()
	veri_ver(_veri)

# ---------------------------------------------------------------- v9.6: hoş geldin kartı (ilk açılış)
func hosgeldin_ac() -> void:
	if _plaza == null:
		return
	_hosgeldin_acik = true
	_menu_acik = false
	_lejant_acik = false
	_hedef = {}
	_ust.queue_redraw()
	_poli_iste()

## Tamam / Nasıl okunur? / Esc: kart bir kez görülür (otomatik lejantın yerini aldığı için o da görüldü sayılır).
func hosgeldin_kapat() -> void:
	if not _hosgeldin_acik:
		return
	_hosgeldin_acik = false
	hosgeldin_goruldu = true
	lejant_goruldu = true
	_dugme_hover = ""
	_ayar_kaydet()
	if _ust != null:
		_ust.queue_redraw()
	_poli_iste()

## Yeni veri: yapı değiştiyse görünen sahneyi yeniden kurar; yoksa yalnız durumları tazeler.
func veri_ver(d: Dictionary) -> void:
	if OS.get_environment("OFIS_ORNEK") in ["1", "en"] and d.has("now"):
		Bekleme.sahte_sn = float(d["now"])   # v10a: fikstür saati (bekleme yaşı sabit kalsın)
	_veriyi_isle(d)
	_ilk_veri = true
	if yogunluk != null:
		v8_olaylar.append_array(yogunluk.besle(d, Time.get_ticks_msec() / 1000.0))
	if puantaj != null:
		v8_olaylar.append_array(Olaylar.gun_sonu_kontrol(puantaj, d))
	while v8_olaylar.size() > 20:
		v8_olaylar.pop_front()
	for e8 in v8_olaylar:
		_v8_olay(e8)
	v8_olaylar.clear()
	if _olaylar != null:
		for e in _olaylar.karsilastir(d):
			_olay_dagit(e)
	olay_gorsel.veri(d)
	_hatirlatma_kontrol()   # v10.7: hâlâ bekleyenlere 2 / 5 dk hatırlatma
	_veri = d
	_direktor_izle(d)
	if _serit != null:
		_serit.veri_ver(d)
	yogunluk_uygula()
	if _plaza == null:
		return
	var imza := _imza_hesapla(d)
	var ayar_degisti := AyarKaynak.surum != _ayar_surum_son or Dil.surum != _dil_surum_son   # v9.6: renk/logo/tema/ad düzenlendi: plaza + ofis yeniden kurulur
	_ayar_surum_son = AyarKaynak.surum
	_dil_surum_son = Dil.surum
	if imza != _imza or ayar_degisti:
		_imza = imza
		_plaza_kirli = true
		_ofis_kirli = true
		if gorunum == "detay":   # v9.6: detaydaki oturum başka kata taşındıysa detay yeni katla sürer
			var kk_d := _kat_key_of(_mid, "")
			if kk_d != "" and kk_d != _kat_key:
				_kat_key = kk_d
		if _arka(gorunum) == "ofis" and _floor_bul(_kat_key).is_empty():
			_kariyer_kaynak = "plaza" if gorunum == "kariyer" else _kariyer_kaynak
			_gorunum_ayarla("plaza")
		if gorunum == "detay" and _mudur_bul(_mid).is_empty():
			_gorunum_ayarla("ofis")
		_gorunen_kur()
		_poli_iste()
	else:
		_plaza.veri_guncelle(d)
		if not _kat_key.is_empty():
			_ofis.veri_guncelle(_floor_bul(_kat_key))
		if gorunum == "detay":
			_detay.guncelle(_mudur_bul(_mid), float(d.get("now", 0.0)))
	if gorunum == "ekip" and _ekip != null:
		_ekip.guncelle()
	if gorunum == "brifing" and _brifing != null:
		_brifing.guncelle()
	_ust.queue_redraw()

func _gorunen_kur() -> void:
	if _arka(gorunum) == "plaza":
		if _plaza_kirli:
			_plaza.kur(_veri)
			_plaza_kirli = false
	else:
		if _ofis_kirli:
			_ofis.kur(_floor_bul(_kat_key))
			_ofis_kirli = false
		if gorunum == "detay":
			_detay.guncelle(_mudur_bul(_mid), float(_veri.get("now", 0.0)))
	_hedef = {}
	fare_hareket(_mouse)

# ---------------------------------------------------------------- gezinme
func _sahne() -> Control:
	return _plaza if _arka(gorunum) == "plaza" else _ofis

## Kâğıt kart görünümleri (detay, puantaj, kariyer): ilgili denetim ya da null.
func _kart_gor() -> Control:
	match gorunum:
		"detay": return _detay
		"puantaj": return _pano
		"kariyer": return _kariyer
		"ekip": return _ekip
		"brifing": return _brifing
		"duzenle": return _duzenle
	return null

func _gorunum_ayarla(g: String) -> void:
	gorunum = g
	_hedef = {}
	_pencere_adi_guncelle()
	# pano / kariyer kartı açıkken plaza yazı katmanı gizlenir: kat plakası artığı "Geri" düğmesiyle çakışmasın (v9a)
	_plaza._ovr.visible = not ((g == "puantaj" or g == "kariyer" or g == "ekip" or g == "brifing") and _arka(g) == "plaza")
	_plaza.aktif(_arka(g) == "plaza")
	_ofis.aktif(_arka(g) == "ofis")
	_detay.visible = (g == "detay")
	_pano.visible = (g == "puantaj")
	_kariyer.visible = (g == "kariyer")
	_ekip.visible = (g == "ekip")
	if g == "ekip":
		_ekip.guncelle()
	_brifing.visible = (g == "brifing")
	if g == "brifing":
		_brifing.guncelle()
	if _duzenle != null:
		_duzenle.visible = (g == "duzenle")
	_gorunen_kur()
	_ust.queue_redraw()
	_poli_iste()

func _pencere_adi_guncelle() -> void:
	if not PlatformYol.mac() or DisplayServer.get_name() == "headless":
		return
	var ad := "Overtime"
	if gorunum in ["ofis", "duzenle"] and _kat_key != "":
		var f := _floor_bul(_kat_key)
		if not f.is_empty() and String(f.get("name", "")) != "":
			ad = "Overtime · " + String(f.get("name", ""))
	elif gorunum == "detay" and _mid != "":
		var m := _mudur_bul(_mid)
		if not m.is_empty() and String(m.get("title", "")) != "":
			ad = "Overtime · " + String(m.get("title", ""))
	elif gorunum == "puantaj":
		ad = "Overtime · " + Dil.t("Mesai Defteri")
	get_window().title = ad

func _gecis_yap(f: Callable) -> void:
	if _gecis:
		return
	_gecis = true
	hizli(true)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.09)
	tw.tween_callback(f)
	tw.tween_property(self, "modulate:a", 1.0, 0.13)
	tw.tween_callback(func(): _gecis = false; hizli(false); _poli_iste())

# ---------------------------------------------------------------- macOS dinamik ada (bildirim/küçültme)
var _ada_tm: Timer = null
var _ada_hizli_aktif := false
var _ada_hizli_gen := 0
var _ada_kuyruk: Array = []
var _ada_uyari_aktif := false
var _ada_uyari_mid := ""
var _ada_uyari_anahtar := ""

func _ada_ozet() -> Dictionary:
	var calisan := 0
	var bekleyen := 0
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			var st := String(m.get("state", ""))
			if st == "waiting":
				bekleyen += 1
			elif st == "working":
				calisan += 1
			for w in m.get("workers", []):
				var wst := String(w.get("state", ""))
				if wst == "waiting":
					bekleyen += 1
				elif wst == "working":
					calisan += 1
	var metin := Dil.t("Ofis sakin")
	var bekl := bekleyen > 0
	if bekleyen > 0 and calisan > 0:
		metin = Dil.t("%d bekliyor · %d çalışıyor") % [bekleyen, calisan]
	elif bekleyen > 0:
		metin = Dil.t("%d bekliyor") % bekleyen
	elif calisan > 0:
		metin = Dil.t("%d çalışıyor") % calisan
	return {"metin": metin, "ac_metin": Dil.t("Plazayı aç"), "bekliyor": bekl}

func _ada_hizli_ac(sure: float) -> void:
	if not PlatformYol.mac() or not is_inside_tree():
		return
	if not _ada_hizli_aktif:
		_ada_hizli_aktif = true
		hizli(true)
	_ada_hizli_gen += 1
	var gen := _ada_hizli_gen
	get_tree().create_timer(sure).timeout.connect(func() -> void:
		if gen == _ada_hizli_gen and _ada_hizli_aktif:
			_ada_hizli_aktif = false
			hizli(false)
	)

func _ada_gosterilebilir() -> bool:
	if not PlatformYol.mac():
		return false
	var oyun_tam := oyun_profili != null and oyun_profili.etkin
	return (_kucultuldu or mod == "bildirim") and not oyun_tam

## Dinamik ada için kısa başlık/alt satır üretir (saf: testler doğrudan çağırır).
static func ada_uyari_bicimle(e: Dictionary) -> Dictionary:
	var tur := String(e.get("tur", "bekliyor"))
	var kat := String(e.get("kat", ""))
	var ad := String(e.get("ad", ""))
	var mid := String(e.get("mid", ""))
	var tip := String(e.get("tip", ""))
	var onek := ("%s · " % kat) if kat != "" else ""
	var kim := ad if ad != "" else Dil.t("Müdür")
	var baslik := ""
	var alt := ""
	match tur:
		"bitti":
			baslik = onek + Dil.t("%s tamamlandı") % kim
			var rec := Yazi.ilk_cumle(Yazi.duz(String(e.get("recap", ""))))
			var yed := Yazi.duz(String(e.get("guncel_is", "")))
			alt = Yazi.kisalt_sozcuk(rec if rec != "" else yed, 54)
		"bekliyor", "izin":
			baslik = onek + Dil.t("%s bekliyor") % kim
			var soru := Yazi.duz(String(e.get("soru", "")))
			var yed2 := Yazi.duz(String(e.get("guncel_is", "")))
			alt = Yazi.kisalt_sozcuk(soru if soru != "" else (yed2 if yed2 != "" else Yazi.duz(String(e.get("metin", "")))), 54)
		"isci_bitti":
			var u_ad := ad if ad != "" else Sprites.unvan(tip)
			baslik = Dil.t("%s işini bitirdi") % u_ad
			var sure_m := Detay.fmt_dur(float(e.get("sure", 0.0)))
			alt = (onek + sure_m) if kat != "" else sure_m
		"takildi":
			var u_ad2 := ad if ad != "" else Sprites.unvan(tip)
			baslik = Dil.t("%s takıldı") % u_ad2
			var yanit_m := Dil.t("%s yanıt yok") % Detay.fmt_dur(float(e.get("sure", 0.0)))
			alt = (onek + yanit_m) if kat != "" else yanit_m
		"gun_sonu":
			baslik = Dil.t("Günün özeti")
			alt = Yazi.duz(String(e.get("metin", "")).trim_prefix(Olaylar.gun_sonu_onek()))
		"rekor":
			baslik = Dil.t("Yeni rekor!")
			alt = Yazi.duz(String(e.get("metin", "")))
		_:
			baslik = onek + kim
			alt = Yazi.kisalt_sozcuk(Yazi.duz(String(e.get("metin", ""))), 54)
	return {
		"tur": tur, "baslik": baslik, "alt": alt, "mid": mid,
		"ac_metin": Dil.t("Aç") if mid != "" else Dil.t("Plazayı aç"),
	}

func _ada_uyari_temizle() -> void:
	_ada_kuyruk.clear()
	_ada_uyari_aktif = false
	_ada_uyari_mid = ""
	_ada_uyari_anahtar = ""

func _ada_olay(e: Dictionary) -> void:
	if not PlatformYol.mac():
		return
	var tur := String(e.get("tur", ""))
	if not bool(bildir.get(tur, false)):
		return
	if not _ada_gosterilebilir():
		return
	var u := ada_uyari_bicimle(e)
	var anahtar := "%s|%s|%s" % [tur, String(u["mid"]), String(u["baslik"])]
	if _ada_uyari_aktif and _ada_uyari_anahtar == anahtar:
		return
	for k in _ada_kuyruk:
		if String(k.get("_anahtar", "")) == anahtar:
			return
	u["_anahtar"] = anahtar
	_ada_kuyruk.append(u)
	while _ada_kuyruk.size() > 6:
		_ada_kuyruk.pop_front()
	if not _ada_uyari_aktif:
		_ada_sonraki_uyari()

func _ada_sonraki_uyari() -> void:
	if _ada_kuyruk.is_empty() or not _ada_gosterilebilir():
		_ada_uyari_aktif = false
		_ada_uyari_mid = ""
		_ada_uyari_anahtar = ""
		_ada_esitle(false)
		return
	var u: Dictionary = _ada_kuyruk.pop_front()
	_ada_uyari_aktif = true
	_ada_uyari_mid = String(u.get("mid", ""))
	_ada_uyari_anahtar = String(u.get("_anahtar", ""))
	var sure := 2.4 if not _ada_kuyruk.is_empty() else 3.8
	_ada_hizli_ac(sure + 0.6)
	if not PlatformYol.mac() or DisplayServer.get_name() == "headless" or test:
		return
	var mp := _mac_pencere_nesnesi()
	if mp == null:
		return
	mp.call("ada_uyari_goster", String(u["baslik"]), String(u["alt"]), String(u["tur"]), String(u["ac_metin"]), sure)
	if _ada_tm != null and _ada_tm.is_stopped():
		_ada_tm.start()

func _ada_esitle(animasyon := false) -> void:
	if not PlatformYol.mac():
		return
	if DisplayServer.get_name() == "headless" or test:
		if not _ada_gosterilebilir():
			_ada_uyari_temizle()
		return
	var mp := _mac_pencere_nesnesi()
	if mp == null:
		return
	if not _ada_gosterilebilir():
		_ada_uyari_temizle()
		mp.call("ada_gizle")
		if _ada_tm != null and not _ada_tm.is_stopped():
			_ada_tm.stop()
		return
	var oz := _ada_ozet()
	# Dinamik ada bekleme hâlinde notch içinde görünmez bekler; fare notch'a gelince özetle çıkar, güncellemede ayrıca bildirim açılır.
	mp.call("ada_goster", String(oz["metin"]), String(oz["ac_metin"]), bool(oz["bekliyor"]), false)
	if _ada_tm != null and _ada_tm.is_stopped():
		_ada_tm.start()
	if _ada_uyari_aktif:
		return
	if animasyon:
		var tur := "bekliyor" if bool(oz["bekliyor"]) else "bilgi"
		var sure := 2.2
		_ada_uyari_aktif = true
		_ada_uyari_mid = ""
		_ada_uyari_anahtar = ""
		_ada_hizli_ac(sure + 0.6)
		mp.call("ada_uyari_goster", "Overtime · " + String(oz["metin"]), Dil.t("Yeni güncellemeler burada görünecek"), tur, String(oz["ac_metin"]), sure)

func kat_ac(key: String) -> void:
	if _floor_bul(key).is_empty():
		return
	_gecis_yap(func():
		_kat_key = key
		_ofis_kirli = true
		_gorunum_ayarla("ofis"))

func detay_ac(mid: String) -> void:
	if _mudur_bul(mid).is_empty():
		return
	_detay_kaynak = gorunum if gorunum != "detay" else _detay_kaynak
	_gecis_yap(func():
		_mid = mid
		var kk := _kat_key_of(mid, _kat_key)
		if kk != _kat_key:
			_kat_key = kk
			_ofis_kirli = true
		_detay.goster(_mudur_bul(mid), float(_veri.get("now", 0.0)))
		_gorunum_ayarla("detay"))

func geri() -> void:
	if gorunum == "brifing":
		var hedef_b := _brifing_kaynak
		_gecis_yap(func(): _gorunum_ayarla(hedef_b))
	elif gorunum == "ekip":
		if _ekip.arsiv_acik_mi():
			_ekip.arsiv_kapat()
			_poli_iste()
			return
		var hedef_e := _ekip_kaynak
		_gecis_yap(func(): _gorunum_ayarla(hedef_e))
	elif gorunum == "kariyer":
		var hedef_k := _kariyer_kaynak
		_gecis_yap(func(): _gorunum_ayarla(hedef_k))
	elif gorunum == "puantaj":
		_gecis_yap(func(): _gorunum_ayarla("plaza"))
	elif gorunum == "duzenle":
		_gecis_yap(func(): _gorunum_ayarla("ofis"))
	elif gorunum == "detay":
		var hedef_g := _detay_kaynak
		_gecis_yap(func(): _gorunum_ayarla(hedef_g))
	elif gorunum == "ofis":
		if _ofis.arsiv_acik_mi():
			_ofis.arsiv_kapat()
			_poli_iste()
			return
		_gecis_yap(func(): _gorunum_ayarla("plaza"))

## v8 B1: Puantaj panosunu aç (düğme, sağ tık menüsü, lobi tabelası, tepsi menüsü). Şerit/bildirim modundaysa önce plazaya döner.
func puantaj_ac() -> void:
	if mod != "plaza":
		mod_uygula("plaza")
	elif DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
	if _plaza == null or gorunum == "puantaj" or _gecis:
		return
	_lejant_acik = false
	_menu_acik = false
	_gecis_yap(func():
		_pano.goster()
		_gorunum_ayarla("puantaj"))

## v10.2b: Ekip ağacı kartı (düğme, sağ tık menüsü, tepsi, detaydaki "+N daha"). kat_key boşsa: plazada üzerindeki/seçili kat, yoksa direktörü olan ilk kat, yoksa ilk kat.
## Şerit/bildirim modundaysa önce plazaya döner. Açıldığı görünüm saklanır (Esc / ← oraya döner); detaydan geri dönüş ağaca döner.
func ekip_agaci_ac(kat_key_ := "") -> void:
	if mod != "plaza":
		mod_uygula("plaza")
	elif DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
	if _plaza == null or _gecis:
		return
	var key := kat_key_
	if key == "" or _floor_bul(key).is_empty():
		key = _ekip_varsayilan_kat()
	if key == "" or _floor_bul(key).is_empty():
		return
	_lejant_acik = false
	_menu_acik = false
	if gorunum != "ekip":
		var g := gorunum
		if g in ["kariyer", "puantaj", "duzenle", "brifing"]:
			g = _arka(g)
		_ekip_kaynak = g
	_gecis_yap(func():
		_ekip.goster(key)
		if _arka("ekip") == "ofis" and _kat_key != key:
			_kat_key = key
			_ofis_kirli = true
		_gorunum_ayarla("ekip"))

## v10.3 E5: Günün brifingi kartı (Ekip ağacındaki "Brifing" düğmesi, tepsi menüsü). kat_key boşsa ekip_agaci_ac ile aynı varsayılan kat.
## Açıldığı görünüm saklanır (Esc / ← oraya döner; ekip ağacından açıldıysa ağaca).
func brifing_ac(kat_key_ := "") -> void:
	if mod != "plaza":
		mod_uygula("plaza")
	elif DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
	if _plaza == null or _gecis:
		return
	var key := kat_key_
	if key == "" or _floor_bul(key).is_empty():
		key = _ekip_varsayilan_kat()
	if key == "" or _floor_bul(key).is_empty():
		return
	_lejant_acik = false
	_menu_acik = false
	if gorunum != "brifing":
		var g := gorunum
		if g in ["kariyer", "puantaj", "duzenle", "brifing"]:
			g = _arka(g)
		_brifing_kaynak = g
	_gecis_yap(func():
		_brifing.goster(key)
		if _arka("brifing") == "ofis" and _kat_key != key:
			_kat_key = key
			_ofis_kirli = true
		_gorunum_ayarla("brifing"))

func _ekip_varsayilan_kat() -> String:
	if gorunum == "plaza" and not _hedef.is_empty():
		var kk := String(_hedef.get("kat_key", ""))
		if kk != "" and not _floor_bul(kk).is_empty():
			return kk
	if _kat_key != "" and not _floor_bul(_kat_key).is_empty():
		return _kat_key
	var katlar: Array = _veri.get("floors", [])
	for f in katlar:
		for m in f.get("managers", []):
			if String(m.get("rutbe", "")) == "direktor":
				return String(f.get("key", ""))
	return String(katlar[0].get("key", "")) if katlar.size() > 0 else ""

## v9.6: "Ofisini düzenle" paneli (OfisDuzenle, scripts/ofis_duzenle.gd). Panel dosyası yoksa/derlenmiyorsa false döner, hiçbir şey olmaz.
func duzenle_ac(kat_key: String) -> bool:
	if _plaza == null or _duzenle == null or _gecis:
		return false
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return false
	_lejant_acik = false
	_menu_acik = false
	_gecis_yap(func():
		_kat_key = kat_key
		_ofis_kirli = true
		if _duzenle.has_method("goster"):
			_duzenle.call("goster", f)
		_gorunum_ayarla("duzenle"))
	return true

## Panel bir değişiklik yazdıktan sonra çağırır: yeni ayarla veriyi hemen yeniden tarar, açık ofis/plaza sahnesini yeniden kurar.
func ofis_yenile() -> void:
	_tara()   # veri_ver: AyarKaynak.surum değiştiği için görünen sahne (plaza/ofis) yeniden kurulur
	if _plaza == null:
		return
	_ust.queue_redraw()
	_poli_iste()

## v8 B2: Kariyer kartı. tur: "mudur" | "isci". Açıldığı görünüm (Esc / ← ile dönülecek yer) saklanır.
func kariyer_ac(ad_: String, tur_: String) -> void:
	if _plaza == null or ad_ == "" or _gecis:
		return
	_menu_acik = false
	_kariyer_kaynak = gorunum if gorunum != "kariyer" else _kariyer_kaynak
	_gecis_yap(func():
		_kariyer.goster(ad_, tur_)
		_gorunum_ayarla("kariyer"))

func lejant_ac() -> void:
	_lejant_acik = true
	_menu_acik = false
	_ust.queue_redraw()
	_poli_iste()

func lejant_kapat() -> void:
	if _lejant_acik:
		_lejant_acik = false
		if not lejant_goruldu:
			lejant_goruldu = true
			_ayar_kaydet()
		_ust.queue_redraw()
		_poli_iste()

func kapat() -> void:
	if not test:
		_ayar_kaydet()
	get_tree().quit()

# ---------------------------------------------------------------- kaydırma (çubuk, sürükleme, tuşlar)
## Görünüme göre kaydırıcı: detay / ofis listesi / plaza katları.
func kaydirici() -> Kaydirici:
	if _plaza == null:
		return null
	match gorunum:
		"detay": return _detay.kay
		"puantaj": return _pano.kay
		"kariyer": return _kariyer.kay
		"ekip": return _ekip.kay
		"brifing": return _brifing.kay
		"duzenle":
			var dk = _duzenle.get("kay") if _duzenle != null else null
			return dk as Kaydirici
		"ofis": return _ofis.kay
	return _plaza.kay

func fare_hareket(p: Vector2) -> void:
	_mouse = p
	if _dugme_goster <= 0.0 and not _menu_acik:
		_poli_iste()
	_dugme_goster = 99.0 if p.x >= 0 else 0.7
	if _gecis:
		return
	var eski_h := _hedef
	var imlec := Input.CURSOR_ARROW
	if _menu_acik:
		_menu_hover = -1
		for i in _menu_ogeler.size():
			if (_menu_ogeler[i]["rect"] as Rect2).has_point(p) and not _menu_ogeler[i].get("baslik", false):
				_menu_hover = i
				imlec = Input.CURSOR_POINTING_HAND
		_hedef = {}
	elif _lejant_acik or _hosgeldin_acik:
		_hedef = {}
		if _hosgeldin_acik:
			_dugme_hover = "hg_tamam" if _hg_tamam_r.has_point(p) else ("hg_lejant" if _hg_lejant_r.has_point(p) else "")
			if _dugme_hover != "":
				imlec = Input.CURSOR_POINTING_HAND
	else:
		var eski_dh := _dugme_hover
		_dugme_hover = _dugme_at(p)
		if _dugme_hover == "" and _duzenle_dugme_at(p):
			_dugme_hover = "duzenle"
		if eski_dh != _dugme_hover:
			_poli_iste()
		var gr := gorunum != "plaza" and _geri_r.has_point(p)
		if _dugme_hover != "" or gr:
			_hedef = {}
			imlec = Input.CURSOR_POINTING_HAND
			if gr:
				_dugme_hover = "geri"
		elif _kart_gor() != null:
			_hedef = _kart_gor().hedef_at(p)
			if not _hedef.is_empty() and String(_hedef.get("tip", "")) != "pasif":
				imlec = Input.CURSOR_POINTING_HAND
		else:
			_hedef = _sahne().hedef_at(p)
			if not _hedef.is_empty():
				imlec = Input.CURSOR_POINTING_HAND
	Input.set_default_cursor_shape(imlec)
	var kgh := _kart_gor()
	if kgh != null and "hover" in kgh and kgh.hover != String(_hedef.get("kimlik", "")):
		kgh.hover = String(_hedef.get("kimlik", ""))
		kgh.queue_redraw()
		if "_ic" in kgh and kgh._ic != null:
			kgh._ic.queue_redraw()
	if kgh == null:
		_sahne().vurgula(_hedef)
	if not _hedef_ayni(eski_h, _hedef):
		_hedef_t0 = Time.get_ticks_msec()   # v10.1: plaza hover kartı 0,3 sn gecikmeyle çıkar
		if gorunum == "plaza" and not _hedef.is_empty() and hover_gecikme_sn > 0.0:
			_kart_gecikme_baslat()
		_poli_iste()
	var kz_h := kaydirici()
	if kz_h != null and kz_h.hover_ayarla(p):
		match gorunum:
			"ofis": _ofis._ovr.queue_redraw()
			"detay", "puantaj", "kariyer", "ekip", "brifing": _kart_gor()._ic.queue_redraw()
			"duzenle":
				if _duzenle != null and "_ic" in _duzenle and _duzenle._ic != null:
					_duzenle._ic.queue_redraw()
			_: _plaza._ovr.queue_redraw()
	_ust.queue_redraw()

## v10.1: hover gecikmesi dolunca kartı çizdir (fare durunca çıkar; yalnız bir kez tetiklenen tek atımlık zamanlayıcı, boşta çizim yok).
func _kart_gecikme_baslat() -> void:
	if _kart_tm == null:
		_kart_tm = Timer.new()
		_kart_tm.one_shot = true
		_kart_tm.timeout.connect(_kart_gecikme_tik)
		add_child(_kart_tm)
	_kart_tm.start(hover_gecikme_sn + 0.01)

## Zamanlayıcı eşikten birkaç ms erken tetiklenebilir: kalan süre varsa yeniden kurulur, yoksa kart çizdirilir.
func _kart_gecikme_tik() -> void:
	var kalan := hover_gecikme_sn * 1000.0 - float(Time.get_ticks_msec() - _hedef_t0)
	if kalan > 0.0:
		_kart_tm.start(kalan / 1000.0 + 0.01)
		return
	if _ust != null:
		_ust.queue_redraw()

func _hedef_ayni(a: Dictionary, b: Dictionary) -> bool:
	return String(a.get("tip", "")) == String(b.get("tip", "")) and String(a.get("kimlik", "")) == String(b.get("kimlik", ""))

func _ustte_degistir() -> void:
	hep_ustte = not hep_ustte
	if hep_ustte and masaustu_widget:
		masaustu_widget = false
		_masaustu_pencere_uygula()
	if DisplayServer.get_name() != "headless" and _ust_uygula_mi():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte and not masaustu_widget)
	_ayar_kaydet() if not test else null
	_ust.queue_redraw()
