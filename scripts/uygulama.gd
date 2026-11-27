extends Control
## Overtime (eski adı Ofis) v7 — masaüstü nesnesi: çerçevesiz şeffaf pencere + bina/ada şekilli tıklama bölgesi.
## Gezinme: Plaza → Kat (Ofis) → Detay. Salt okunur. Esc = geri. Sağ tık = menü.
## Sahne arayüzü (plaza/ofis): kur(d) veri_guncelle(d) aktif(b) hedef_at(p)->Dictionary vurgula(h) dugme_konum()->Vector2 kaydir(dir)
## Public: veri_ver(d) · kat_ac(key) · detay_ac(mid) · geri() · fare_hareket(p) · fare_tikla(p, buton) · menu_ac(p) · lejant_ac()
##         gorunum ("plaza" | "ofis" | "detay" | "puantaj" | "kariyer") · otomatik_konum · test (OFIS_TEST=1)
##         v8 B: puantaj_ac() · kariyer_ac(ad, tur) · yogunluk_zorla(seviye, gece) · konfeti_baslat() · csv_yolu(tarih) · mesai_esik_ayarla(sn)

const W := 420
const H := 660
const BTN := 28.0
const MENU_SATIR := 30.0
const MENU_W := 244.0
const SURUM := 9                        ## v9c: 9 -> hep üstte bir kez AÇILIR (kullanıcının eski false ayarı; sonrası kullanıcının seçimi)
const ESIK := 4.0

var otomatik_konum := true
var test := false
var veri_kaynagi: Callable
var gorunum := "plaza"
var olcek := 1.0
var hep_ustte := true                   ## v5: varsayılan AÇIK (eski ayar dosyasında bir kez açılır)
var test_ust_zorla := false             ## test: hep üstte bayrağı test modunda da uygulansın (gizli masaüstü)
var bosverilen := {}                    ## {oturum_id: last_active} "Boşver" kayıtları # dil: yok (yorum)
var _surum_gecis := false
var lejant_goruldu := false
var saat := 14.0
var saat_zorla := -1.0

var _kat_key := ""
var _mid := ""
var _veri := {"now": 0.0, "floors": []}
var _imza := "#ilk"   # v9.6: ilk veri boş olsa da (imza "") plaza bir kez kurulsun
var _plaza_kirli := true
var _ofis_kirli := true
var _plaza: Control
var _ofis: Control
var _detay: Control
var _ust: Control
var _mouse := Vector2(-100, -100)
var _hedef := {}
var _gecis := false
var _kare := 0
var _okuyucu: Okuyucu
var _hata_metni := ""
var _poli_say := -1
var _menu_acik := false
var _menu_pos := Vector2.ZERO
var _menu_ogeler: Array = []   # {ad, eylem, rect}
var _menu_hover := -1
var _lejant_acik := false
var _lejant_kapat_r := Rect2()
var _dugme_goster := 0.0
var _dugme_hover := ""
var _isim_w: Window = null
var _bas_basili := false
var _bas_nokta := Vector2.ZERO
var _bas_ekran := Vector2i.ZERO
var _bas_pencere := Vector2i.ZERO
var _suruklendi := false
var _ayar_yol := "user://ofis_ayarlar.json"
var _saat_kontrol := 0.0
var _poli := PackedVector2Array()
var _geri_r := Rect2(10, 10, 74, 30)
var _poli_istek := false
var _detay_kaynak := "ofis"
var _kz: Kaydirici = null              ## basılı kaydırma (çubuk / içerik sürükleme)
var _tik_bekle := false                ## kaydırılabilir bölgede basış: sürüklenmezse bırakınca tıklama sayılır
var _tik_nokta := Vector2.ZERO
var _geri_yol: GeriYol
var gorev_cubugunda_gizle := true         ## v8b: görev çubuğu + alt-tab'tan gizle (gorev_gizle.exe gözcüsü); tepsi menüsü "Görev çubuğunda göster" # dil: yok (yorum)
var gozcu_pid := -1                       ## gözcü sürecin PID'i (yalnız kendi başlattığım)
var gozcu_yolu := ""
var olay_gorsel := OlayGorsel.new()       ## v8b: olay anı (plaza yanıp sönme + balon + rozet, şerit rozet + sayaç) durumu
var test_plaza_ekranda := false           ## test: plaza "ekranda" sayılsın (varsayılan: testte eski kart davranışı; v8b testi açar)

## v8 B: Puantaj panosu, kariyer kartı, yoğunluk görselleri, konfeti
var _pano: PuantajPano
var _kariyer: KariyerKarti
var _ekip: EkipAgaci                    ## v10.2b: Ekip ağacı kâğıt kartı
var _brifing: BrifingKarti              ## v10.3 E5: Günün brifingi kâğıt kartı
var _brifing_kaynak := "plaza"        ## brifing hangi görünümden açıldı (geri dönüş hedefi; "ekip" olabilir)
var _ekip_kaynak := "plaza"            ## ekip ağacı hangi görünümden açıldı (geri dönüş hedefi)
var _kariyer_kaynak := "plaza"          ## kariyer kartı hangi görünümden açıldı (geri dönüş hedefi)
var zorla_seviye := ""                  ## OFIS_YOGUNLUK=sakin|normal|yogun|haldir (test/önizleme); boş: gerçek yoğunluk
var zorla_gece := false                 ## OFIS_GECE=1
const PLAZA_GORUNUMLER := ["kesit", "kapali"]   ## v9d: "karma" eski değeri kapali sayılır (_pg_norm)
const PLAZA_GORUNUM_AD := ["Kesit (açık katlar)", "Kapalı bina (üstüne gelince açılır)"]   # dil: yok (kullanımda Dil.t)
var plaza_gorunum := "kapali"            ## v9d: kesit | kapali (varsayılan; "karma" = kapali). ayar: plaza_gorunum, OFIS_PLAZA_GORUNUM
var pg_secildi := false                ## v9d: kullanıcı görünümü kendisi seçti mi (v9 varsayılanı kesit tek seferlik kapaliya geçer)
static func _pg_norm(g: String) -> String:
	return "kapali" if g == "karma" else g
var _menu_alt := ""                      ## v9a: sağ tık menüsünde açık alt menü ("" ana menü, "gorunum")
var _menu_nokta := Vector2.ZERO
## v9.6: düzenleme menüleri, metin penceresi, ofis düzenleme paneli, hoş geldin kartı
var _menu_kat := ""                      ## menü açılırken hedef katın anahtarı (alt menüler kullanır)
var _menu_mid := ""                      ## menü açılırken hedef müdürün kimliği
var _menu_hedefler: Array = []           ## alt menü hedef adları (eylem "altina:<i>" / "tasi:<i>")
var _duzenle: Control                    ## OfisDuzenle paneli (scripts/ofis_duzenle.gd varsa)
var hosgeldin_goruldu := false           ## ayar: hosgeldin_goruldu
var _hosgeldin_acik := false
var _hg_tamam_r := Rect2()
var _hg_lejant_r := Rect2()
var dil_ayar := ""                      ## v10: kullanıcının seçtiği arayüz dili "en" | "tr" (ayar dosyası "dil"); Dil.varsayilan(dil_ayar) etkin dili verir
var _dil_yaz_gerek := false              ## ayar dosyası var ama "dil" yok (eski kullanıcı): "tr" olarak bir kez yazılır
var dil_degisti_say := 0                 ## test: kullanıcı dil seçimi sayısı
var _dil_surum_son := 0                  ## Dil.surum izleme: değişince plaza/ofis yeniden kurulur
var _ayar_surum_son := 0                 ## AyarKaynak.surum izleme: değişince plaza/ofis yeniden kurulur
var _metin_w: Window = null
var _metin_le: LineEdit = null
var _metin_cb := Callable()
var zorla_eszaman := -1                 ## test: "haldır huldur: N iş aynı anda" sayısı # dil: yok (yorum)
var mesai_esik_sn := 600                ## ayar: puantaj_esik_sn (300 / 600 / 900)
var v8_gecmis: Array = []               ## dağıtılan gun_sonu / rekor olayları (son 20; test)
var konfeti_say := 0
var _konfeti_bas := 0                   ## msec; 0: yok
var _konfeti_tm: Timer
var _yeniden_hesap_bekle := true        ## Puantaj ilk taraması + Isimler ad ataması sonrası bir kez yeniden hesap
var _yeniden_hesap_say := 0
var _ilk_veri := false
var _ekip_onb := -1.0
var _ekip_onb_t := -100.0
var _ayin_onb := {}
var _ayin_onb_t := -100.0

## v4: modlar, olaylar, ses, bildirim
var mod := "plaza"                      ## "plaza" | "serit" | "bildirim"
var ses_acik := true
var ses_duzey := "orta"                 ## dusuk | orta | yuksek
var bildir := {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false, "gun_sonu": true, "rekor": false, "izin": true}   ## v8: gun_sonu açık, rekor kapalı (konfeti her durumda)
var kart_konum := "sag_ust"             ## sag_ust | sol_ust | sag_alt | sol_alt
var serit_cx := -1                       ## şerit merkez x (ekran), -1: üst orta
var serit_y := 0
var _olaylar: Olaylar
var puantaj: Puantaj                     ## v8 A: Mesai Defteri verisi (gösterim B işinde); OFIS_PUANTAJ=0 kapatır, test modunda varsayılan kapalı
var yogunluk: Yogunluk                   ## v8 A: ofis yoğunluğu (besle her tara() sonucunda)
var v8_olaylar: Array = []               ## gun_sonu / rekor olayları (B arayüzü tüketir; en çok 20)
var _bildirim: Bildirim
var _tepsi: Tepsi
var _serit: Serit
var _serit_pencere: Window
var _tm: Timer
var _ekran_yol := ""
var _ekran_say := 0

func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)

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
			return JSON.parse_string(f.get_as_text())
	elif not veri_kaynagi.is_valid():
		_okuyucu = Okuyucu.new()
		veri_kaynagi = func() -> Dictionary: return _okuyucu.tara()
	_olaylar = Olaylar.new()
	yogunluk = Yogunluk.new()
	yogunluk.tz_sn = Puantaj.sistem_tz()
	if OS.get_environment("OFIS_PUANTAJ") == "1" or (not test and OS.get_environment("OFIS_PUANTAJ") != "0"):
		puantaj = Puantaj.new("", "user://puantaj_test_uyg" if test else "", _ayar_yol)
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

## Test ortamında pencereler gerçek ekranın dışına itilir (gizli masaüstü zaten ayrı; ikinci güvence).
func test_ofset() -> Vector2i:
	return Vector2i(-6000, -6000) if test else Vector2i.ZERO

## OFIS_EKRAN=yol.png: 3 sn'de bir kare kaydet (exe doğrulaması).
func _ekran_al() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ekran_say += 1
	var img := get_viewport().get_texture().get_image()
	var yol := _ekran_yol.replace(".png", "_%d.png" % _ekran_say) if _ekran_yol.ends_with(".png") else _ekran_yol
	img.save_png(yol)
	if _serit != null and _serit.pencere != null:
		_serit.pencere.get_texture().get_image().save_png(yol.replace(".png", "_serit.png"))
	if _bildirim != null and _bildirim.pencere != null:
		_bildirim.pencere.get_texture().get_image().save_png(yol.replace(".png", "_kart.png"))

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
	if not ilk and eski == "plaza" and DisplayServer.get_name() != "headless":
		_kayit_konum = DisplayServer.window_get_position()
		_konum_var = true
	mod = m
	var headless := DisplayServer.get_name() == "headless"
	if otomatik and m != "plaza" and not headless:
		# v9.6.1: oyun öne geldi -> ağır sahne temizliğinden ÖNCE hep üstte kalksın ve pencere ekrandan çekilsin
		# (DXGI tam ekran oyun üstte TOPMOST pencere görürse tam ekrana dönemeyebilir). Odak/aktivasyon yok.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)   # ÖNCE odaksız: Godot bayrak değişiminde odaksız pencereye SWP_NOACTIVATE verir
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
		DisplayServer.window_set_position(Vector2i(-32000, -32000))
	if m == "plaza":
		_serit_birak()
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
		if not headless:
			# pencere küçülmeden önce ölçekleme kapatılır: aksi halde 87x28 / 1x1 pencerede dönüşüm tekil olur (affine_invert det == 0)
			var sw := get_window()
			sw.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			sw.content_scale_size = Vector2i.ZERO
			sw.min_size = Vector2i(0, 0)
		_sahneleri_birak()
		custom_minimum_size = Vector2.ZERO
		size = Vector2(Serit.TAM, Serit.YUK)
		if m == "serit":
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
			_serit_birak()
			if not headless:
				_pencere_sakla()
		_tm.wait_time = 3.0
		_tara()
	_uyku_ayarla()
	yogunluk_uygula()
	if _geri_yol != null:
		# v10a: profil (tam ekran) bildirim modunda sıcak köşe/hap/onay kartı yok (oyunda fare köşede durabilir)
		_geri_yol.mod_degisti("plaza" if (otomatik and m == "bildirim") else m)
		if m == "bildirim" and not otomatik:
			if ilk:
				_geri_yol.hap_goster()      # açılışta bildirim modu: ilk 5 sn dönüş hapı kendiliğinden görünür
			else:
				_geri_yol.kart_goster()     # mod geçişinde onay kartı (6 sn)
	_tm.start()
	if not ilk:
		_ayar_kaydet()

## Tepsi simgesi sol tık / çift tık: doğrudan plazaya dön (küçültülmüşse geri getir).
func plazaya_don() -> void:
	if mod != "plaza":
		mod_uygula("plaza")
	elif DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_WINDOWED
		if not _plaza_gorunur():
			mod_uygula("plaza", false)   # boyut 1x1 kalmışsa tam kurulum
		else:
			_one_getir()

## Plaza penceresi gerçekten görünür boyutta mı (headless: her zaman evet).
func _plaza_gorunur() -> bool:
	return DisplayServer.get_name() == "headless" or DisplayServer.window_get_size().x >= 64

## Plazayı öne getir: ALWAYS_ON_TOP aç-kapa (ön plan hakkı gerekmez) + ön plana al.
## YALNIZ kullanıcı plazayı açıkça seçtiğinde çağrılır (tepsi, menü, hap). Veri yenilemesi ve olaylar ASLA çağırmaz (odak çalmaz).
func _one_getir() -> void:
	one_getir_say += 1   # test sayacı (testte gerçek çağrı yapılmaz)
	if DisplayServer.get_name() == "headless" or test:
		return
	odak_al()   # kullanıcı plazayı seçti: odaklanabilir olsun (v9.6.1)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte)
	DisplayServer.window_move_to_foreground()

var one_getir_say := 0

## v10.1: Stüdyo Direktörü giriş anı (SES YOK, kart YOK, öne getirme YOK, odak/bayrak değişikliği YOK)
var direktor_giris_say := 0
var _dir_durum := {}            ## mid -> son görülen state (ilk taramada yalnız taban kurulur)
var _dir_baz := false
var _dir_son_ms := {}           ## mid -> son giriş anı (msec); aynı oturum için 30 dk
const DIR_ARALIK_MS := 30 * 60 * 1000
var hover_gecikme_sn := 0.3     ## v10.1: plaza hover kartı gecikmesi (fare aynı hedefte durunca çıkar)
var _hedef_t0 := 0
var _kart_tm: Timer = null
var son_hover_kart_r := Rect2() ## test: son çizilen plaza hover kartı
var son_hover_kat_r := Rect2()  ## test: o kartın hizalandığı katın tam dikdörtgeni
var son_hover_baslik := ""      ## test: kart başlığı (mantıksal metin, "★ " önekli olabilir)

## Boşta uyku süresi (low processor mode): plaza 33 ms, şerit 100 ms, bildirim 250 ms; animasyon sürerken 16 ms.
var _hizli_say := 0

func hizli(a: bool) -> void:
	_hizli_say = maxi(0, _hizli_say + (1 if a else -1))
	_uyku_ayarla()

func _uyku_ayarla() -> void:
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
	win.position = Vector2i(-32000, -32000)
	DisplayServer.window_set_mouse_passthrough(PackedVector2Array())

func _serit_birak() -> void:
	if _serit_pencere != null and is_instance_valid(_serit_pencere):
		_serit_pencere.queue_free()
	elif _serit != null and is_instance_valid(_serit):
		_serit.queue_free()
	_serit_pencere = null
	_serit = null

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
	if DisplayServer.get_name() == "headless" or OS.get_name() != "Windows" or not gorev_cubugunda_gizle or gozcu_pid > 0:
		return
	if OS.get_environment("OFIS_GOREV_GIZLE") == "0":
		return
	gozcu_yolu = _gozcu_bul()
	if gozcu_yolu == "":
		return
	var hwnd := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	gozcu_pid = OS.create_process(gozcu_yolu, [str(hwnd), str(OS.get_process_id())])

func gorev_gizle_durdur() -> void:
	if gozcu_pid > 0:
		OS.kill(gozcu_pid)
	gozcu_pid = -1

## v10.3: şerit token satırı varsayılanı = res://ayarlar.json "serit_token" (yoksa false).
func _serit_token_varsayilan() -> bool:
	var y := "res://ayarlar.json"
	if FileAccess.file_exists(y):
		var d = JSON.parse_string(FileAccess.get_file_as_string(y))
		if d is Dictionary:
			return bool(d.get("serit_token", false))
	return false

## Tepsi menüsü "Şeritte token satırı": kullanıcı ayarına yazılır (kişisel katmana değil).
func serit_token_ayarla(a: bool) -> void:
	serit_token = a
	_stok_t = -100.0
	_ayar_kaydet()
	yogunluk_uygula()

## Şerit satırı metni "Bugün ≈1,2M token · yönetici %62"; kapalı / veri yok: "". 20 sn önbellek (çizimde hesap yok).
func _serit_token_metni() -> String:
	if not serit_token or puantaj == null or not puantaj.hazir_mi:
		return ""
	var t := Time.get_ticks_msec() / 1000.0
	if t - _stok_t > 20.0:
		_stok_t = t
		var bu: Dictionary = puantaj.token_bugun()
		var top := int(bu["toplam"]["token"])
		_stok_metin = "" if top <= 0 else Dil.t("Bugün %s token · yönetici %s") % [Bekleme.token_metni(top), PuantajPano.yuzde(float(int(bu["yonetici"]["token"])) / float(top))]
	return _stok_metin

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

func _ust_uygula_mi() -> bool:
	return not test or test_ust_zorla

## "Hep üstte" bayrağı odak kaybında ya da başka bir nedenle düşerse geri koy (plaza modu).
## v9.6.1 odak güvenliği. Plaza varsayılan odaksız (WS_EX_NOACTIVATE benzeri; tıklama alır). Yalnız KULLANICI plazaya tıklayınca ya da
## plazayı açıkça seçince (_one_getir) odaklanabilir olur; uygulama odağı kaybedince yine odaksız. Test modunda hep odaksız.
var odak_al_say := 0   ## test sayacı
func odak_al() -> void:
	if DisplayServer.get_name() == "headless" or test or mod != "plaza":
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
	if DisplayServer.get_name() == "headless" or mod != "plaza" or not hep_ustte or not _ust_uygula_mi():
		return false
	if not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
		return true
	return false

func hep_ustte_ayarla(v: bool) -> void:
	hep_ustte = v
	if DisplayServer.get_name() != "headless" and _ust_uygula_mi() and mod == "plaza":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte)
	_ayar_kaydet()
	if _ust != null:
		_ust.queue_redraw()

# ---------------------------------------------------------------- ayar / pencere
func _gercek_saat() -> float:
	if saat_zorla >= 0.0:
		return saat_zorla
	if zorla_gece:
		return 23.5
	var t := Time.get_datetime_dict_from_system()
	return float(t["hour"]) + float(t["minute"]) / 60.0

func _ayar_yukle() -> void:
	if not FileAccess.file_exists(_ayar_yol):
		dil_ayar = "en"   # v10: hiç ayar dosyası yok = yeni kurulum -> İngilizce
		Dil.ayarla(Dil.varsayilan(dil_ayar))
		_dil_yaz_gerek = false   # v10.4: ilk açılışta hiçbir ayar dosyasına yazılmaz (ad durumu artık ofis_durum.json'da)
		serit_token = _serit_token_varsayilan()
		return
	var f := FileAccess.open(_ayar_yol, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		var kd := String(d.get("dil", ""))
		# v10: dosya var ama "dil" yok = eski (v10 öncesi) kullanıcı -> Türkçe (bir kez yazılır).
		# v10.4: eski kullanıcı dosyasında "surum" (her _ayar_kaydet) ya da "mudur_sira" (v10.4 öncesi ad durumu) vardır;
		# yalnız kullanıcı katmanı yazımıyla (kat adı, şerit etiketi…) oluşmuş yeni dosya İngilizce kalır.
		var eski_kullanici: bool = d.has("surum") or d.has("mudur_sira")
		dil_ayar = kd if kd in Dil.DILLER else ("tr" if eski_kullanici else "en")
		Dil.ayarla(Dil.varsayilan(dil_ayar))
		_dil_yaz_gerek = kd == "" and eski_kullanici
		olcek = clampf(float(d.get("olcek", 1.0)), 1.0, 2.0)
		var sv := int(d.get("surum", 0))
		if sv < SURUM:
			hep_ustte = true
			_surum_gecis = true
		else:
			hep_ustte = bool(d.get("ust", true))
		if d.get("bosverilen") is Dictionary:
			bosverilen = (d["bosverilen"] as Dictionary).duplicate()
		lejant_goruldu = bool(d.get("lejant", false))
		hosgeldin_goruldu = bool(d.get("hosgeldin_goruldu", bool(d.get("lejant", false))))   # v9.6: lejantı görmüş eski kullanıcıya hoş geldin kartı çıkmaz
		if d.has("x") and d.has("y") and otomatik_konum:
			_kayit_konum = Vector2i(int(d["x"]), int(d["y"]))
			_konum_var = true
		mod = String(d.get("mod", "plaza")) if (not test or OS.get_environment("OFIS_MOD_DOSYA") == "1") else "plaza"
		ses_acik = bool(d.get("ses", true))
		ses_duzey = String(d.get("duzey", "orta"))
		kart_konum = String(d.get("kart", "sag_ust"))
		var b = d.get("bildir", null)
		if b is Dictionary:
			for k in bildir:
				if b.has(k):
					bildir[k] = bool(b[k])
		serit_cx = int(d.get("serit_cx", -1))
		serit_y = int(d.get("serit_y", 0))
		mesai_esik_sn = int(clampf(float(d.get("puantaj_esik_sn", 600)), 130.0, 3600.0))
		gorev_cubugunda_gizle = bool(d.get("gorev_cubugunda_gizle", true))
		otomatik_yapistir = bool(d.get("otomatik_yapistir", true))
		oyun_profili_acik = bool(d.get("oyun_profili", true))
		serit_token = bool(d.get("serit_token", _serit_token_varsayilan()))
		if (not test or OS.get_environment("OFIS_MOD_DOSYA") == "1") and _pg_norm(String(d.get("plaza_gorunum", "kesit"))) in PLAZA_GORUNUMLER:
			pg_secildi = bool(d.get("pg_secildi", false))
			plaza_gorunum = _pg_norm(String(d.get("plaza_gorunum", "kesit")))
			if plaza_gorunum == "kesit" and not pg_secildi:
				plaza_gorunum = "kapali"   # v9d tek seferlik geçiş: v9 varsayılanı kesit, kullanıcı seçmediyse yeni varsayılana

var _kayit_konum := Vector2i.ZERO
var _konum_var := false

func _ayar_kaydet() -> void:
	if mod == "plaza" and DisplayServer.get_name() != "headless":
		_kayit_konum = DisplayServer.window_get_position()
		_konum_var = true
	var mevcut := {}
	if FileAccess.file_exists(_ayar_yol):
		var eski = JSON.parse_string(FileAccess.get_file_as_string(_ayar_yol))
		if eski is Dictionary:
			mevcut = eski   # kat_adlari gibi başka anahtarları koru
	mevcut.merge({"x": _kayit_konum.x, "y": _kayit_konum.y, "olcek": olcek, "ust": hep_ustte, "lejant": lejant_goruldu, "hosgeldin_goruldu": hosgeldin_goruldu,
			"mod": oyun_profili.kayit_modu(mod) if oyun_profili != null else mod, "oyun_profili": oyun_profili_acik, "serit_token": serit_token, "ses": ses_acik, "duzey": ses_duzey, "bildir": bildir, "kart": kart_konum, "serit_cx": serit_cx, "serit_y": serit_y, "surum": SURUM, "bosverilen": bosverilen,
			"gun_sonu_bildirim": bool(bildir.get("gun_sonu", true)), "puantaj_esik_sn": mesai_esik_sn, "gorev_cubugunda_gizle": gorev_cubugunda_gizle, "otomatik_yapistir": otomatik_yapistir, "plaza_gorunum": plaza_gorunum, "pg_secildi": pg_secildi, "dil": dil_ayar if dil_ayar != "" else ("en" if Dil.en_mi() else "tr")}, true)
	var f := FileAccess.open(_ayar_yol, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(mevcut))

func _pencere_ayarla() -> void:
	if DisplayServer.get_name() == "headless" or mod != "plaza":
		return
	var win := get_window()
	var sc := olcek
	var ur := DisplayServer.screen_get_usable_rect()
	if not test:
		sc = minf(sc, float(ur.size.y) * 0.97 / float(H))
	var ws := Vector2i(int(roundf(W * sc)), int(roundf(H * sc)))
	win.size = ws
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte and _ust_uygula_mi())
	if otomatik_konum:
		if _konum_var and ur.grow(200).has_point(_kayit_konum + ws / 2):
			win.position = _kayit_konum
		else:
			win.position = ur.position + ur.size - ws - Vector2i(10, 10)

## v10: yalnız "dil" anahtarını yazar (ayar dosyası yeni kurulumda ya da eski kullanıcıda dil kaydı olsun diye); başka anahtarları korur.
func _dil_dosyaya_yaz() -> void:
	var mevcut := {}
	if FileAccess.file_exists(_ayar_yol):
		var eski = JSON.parse_string(FileAccess.get_file_as_string(_ayar_yol))
		if eski is Dictionary:
			mevcut = eski
	mevcut["dil"] = dil_ayar
	var f := FileAccess.open(_ayar_yol, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(mevcut))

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

## v9d: plaza görünümü (kesit | kapali; karma = kapali): tepsi alt menüsü, sağ tık menüsü, ayar, OFIS_PLAZA_GORUNUM.
func plaza_gorunum_ayarla(g: String) -> void:
	g = _pg_norm(g)
	if not g in PLAZA_GORUNUMLER:
		return
	plaza_gorunum = g
	pg_secildi = true
	_ayar_kaydet()
	if _plaza != null:
		_plaza.gorunum_tipi_ayarla(g)
		_hedef = {}
		_plaza._ovr.queue_redraw()
		_poli_iste()

func olcek_ayarla(o: float) -> void:
	olcek = o
	var eski := DisplayServer.window_get_position() + Vector2i(int(W * 0.5), int(H * 0.5)) if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	_pencere_ayarla()
	_ayar_kaydet()
	_poli_iste()

func _poli_iste() -> void:
	if mod != "plaza":
		return
	_poli_say = 3
	_poli_istek = true

func _poligon_hesapla() -> void:
	_poli_istek = false
	if DisplayServer.get_name() == "headless" or mod != "plaza":
		return
	var img := get_viewport().get_texture().get_image()
	_poli = Poligon.hull(img, 4, 0.06)
	if DisplayServer.get_name() != "headless" and _poli.size() >= 3:
		DisplayServer.window_set_mouse_passthrough(_poli)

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

var _tarama_gorev := -1
var _tarama_sonuc: Dictionary = {}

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
			_ust.queue_redraw()
			_poli_iste()

func saat_degistir(s: float) -> void:
	saat = s
	if _plaza == null:
		return
	_plaza.saat_ayarla(s)
	_ofis.saat_ayarla(s)
	_poli_iste()

func _imza_hesapla(d: Dictionary) -> String:
	var s := PackedStringArray()
	for f in d.get("floors", []):
		s.append("F:%s|%s|%s" % [f.get("key", ""), f.get("name", ""), str(f.get("lit", false))])
		for m in f.get("managers", []):
			s.append("M:%s|%s|%s|%s" % [m.get("id", ""), m.get("state", ""), m.get("ad", ""), str(m.get("direktor", false))])
			for w in m.get("workers", []):
				s.append("W:%s|%s|%s|%s" % [w.get("id", ""), w.get("state", ""), w.get("type", ""), w.get("ad", "")])
	return "\n".join(s)

func _floor_bul(key: String) -> Dictionary:
	for f in _veri.get("floors", []):
		if String(f.get("key", "")) == key:
			return f
	return {}

func _mudur_bul(mid: String) -> Dictionary:
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return m
	return {}


## Oturumun kendi katının anahtarı (tıklama hedefi kat anahtarıyla çözülür; yoksa yedek).
func _kat_key_of(mid: String, yedek := "") -> String:
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return String(f.get("key", ""))
	return yedek

## Yeni veriye kalıcı çalışan adlarını yazar, "Boşver" kayıtlarını uygular (waiting -> idle; yeniden etkinleşen kayıt düşer).
func _veriyi_isle(d: Dictionary) -> void:
	Isimler.isle(d)
	# okuyucu dışı veri (örnek model, eski sürüm): güncel iş metni yoksa aynı sırayla türet; hepsi markdown'dan arındırılır
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			if not m.has("guncel_is"):
				var sr := Yazi.duz(String(m.get("soru", "")))
				m["soru"] = sr
				m["guncel_is"] = Okuyucu.guncel_is_sec(sr, String(m.get("current_step", "")), String(m.get("recap", "")), Okuyucu.son_tamam_adim(m.get("plan", [])), String(m.get("title", "")))
				m["surum"] = Okuyucu.surum_bul([String(m.get("current_step", "")), sr, String(m.get("recap", ""))], String(m.get("title", "")))
	var kaydet := false
	for f in d.get("floors", []):
		var degisen := false
		for m in f.get("managers", []):
			var id := String(m.get("id", ""))
			if not bosverilen.has(id):
				continue
			if float(m.get("last_active", 0.0)) > float(bosverilen[id]) + 0.5:
				bosverilen.erase(id)
				kaydet = true
			elif String(m.get("state", "")) == "waiting":
				m["state"] = "idle"
				m["bosverildi"] = true
				degisen = true
		if degisen:
			var lit := false
			for m in f.get("managers", []):
				if String(m.get("state", "")) in ["working", "delegating", "waiting"]:
					lit = true
				for w in m.get("workers", []):
					if String(w.get("state", "")) == "working":
						lit = true
			f["lit"] = lit
	if kaydet:
		_ayar_kaydet()

## Bekleyen müdürü "Bitti" yap: cevap gerekmiyor. Kayıt, o anki last_active ile tutulur.
func bosver(mid: String) -> void:
	var m := _mudur_bul(mid)
	if m.is_empty():
		return
	bosverilen[mid] = float(m.get("last_active", 0.0))
	_ayar_kaydet()
	veri_ver(_veri)

# ---------------------------------------------------------------- v9.4: Claude'a cevap (pano + oturumu aç + yapıştır; ENTER ASLA GÖNDERİLMEZ)
## YALNIZ kullanıcı tıklamasıyla çağrılır (detay düğmeleri/çipler, sağ tık menüsü, cevap penceresi). Olay ya da veri turu asla çağırmaz.
## Test modunda (OFIS_TEST=1) pano, shell_open ve yardımcı ÇAĞRILMAZ; yalnız sayaç/son_claude_url/son_claude_metin kaydedilir.
var claude_gonder_say := 0
var son_claude_url := ""
var son_claude_metin := ""
var oyun_profili_acik := true          ## v10a ayar: tam ekranda kendiliğinden yalnız bildirim (oyun_profili.gd)
var serit_token := false               ## v10.3 ayar (kullanıcı): şeritte "Bugün ≈X token · yönetici %Y" satırı; varsayılan ayarlar.json (false)   # dil: yok
var _stok_t := -100.0                  ## şerit token satırı önbelleği (20 sn)
var _stok_metin := ""
var oyun_profili: OyunProfili = null
var otomatik_yapistir := true            ## ayar dosyası: otomatik_yapistir (yapistir.exe Ctrl+V yollar; Enter asla)
var yapistir_pid := -1
var yapistir_baslat_say := 0
var _cevap_w: Window = null
var _cevap_te: TextEdit = null
var _cevap_mid := ""

static func claude_url_of(local_id: String) -> String:
	var rx := RegEx.new()
	rx.compile("^local_[A-Za-z0-9_-]+$")
	if rx.search(local_id) == null:
		return ""
	return "claude://code/continue?session=" + local_id

func _yapistir_bul() -> String:
	var adaylar := [OS.get_executable_path().get_base_dir().path_join("yapistir.exe"),
			ProjectSettings.globalize_path("res://tools/yapistir/yapistir.exe")]
	for a in adaylar:
		if FileAccess.file_exists(a):
			return a
	return ""

## Yapıştırma yardımcısını başlatır (OS.create_process: bloklamaz). Bulunamazsa sessizce false (yalnız pano).
func yapistir_baslat() -> bool:
	if DisplayServer.get_name() == "headless" or OS.get_name() != "Windows":
		return false
	var y := _yapistir_bul()
	if y == "":
		return false
	yapistir_pid = OS.create_process(y, [])
	yapistir_baslat_say += 1
	return yapistir_pid > 0

## v9.6.2: bildirim kartına tıklanınca oturum açılabilir mi (müdürün geçerli local_id'si var mı).
func oturum_acilabilir(mid: String) -> bool:
	return claude_url_of(String(_mudur_bul(mid).get("local_id", ""))) != ""

var oturum_ac_say := 0   ## kart tıklamasıyla açılan oturum sayısı (test)

## Bildirim kartına tıklama: yalnız oturumu açar (detaydaki "Oturumu aç" ile aynı yol; pano/yapıştırma yok). Olay/veri turu çağırmaz.
func oturum_ac_karttan(mid: String) -> bool:
	oturum_ac_say += 1
	return claude_gonder(mid, "")

func claude_gonder(mid: String, metin: String) -> bool:
	var m := _mudur_bul(mid)
	var url := claude_url_of(String(m.get("local_id", "")))
	var t := metin.strip_edges()
	claude_gonder_say += 1
	son_claude_url = url
	son_claude_metin = t
	var yapistirildi := false
	if not test:
		if t != "":
			DisplayServer.clipboard_set(metin)
		if url != "":
			OS.shell_open(url)
		if t != "" and url != "" and otomatik_yapistir:
			yapistirildi = yapistir_baslat()
	var ipucu := ""
	if t == "":
		ipucu = Dil.t("Claude'da oturum açılıyor.") if url != "" else Dil.t("Bu oturum Claude uygulamasında bulunamadı.")
	elif url == "":
		ipucu = Dil.t("Panoya kopyalandı. Bu oturum Claude uygulamasında bulunamadı.")
	elif yapistirildi or (test and otomatik_yapistir):
		ipucu = Dil.t("Panoya kopyalandı, Claude'a yapıştırılıyor. Olmazsa %s; göndermek için Enter.") % PlatformYol.kisayol("V")
	else:
		ipucu = Dil.t("Panoya kopyalandı · Claude'da %s, sonra Enter.") % PlatformYol.kisayol("V")
	if _geri_yol != null:
		_geri_yol.ipucu_goster(Dil.t("Overtime — Claude'a cevap"), ipucu)
	return url != ""

## Cevap yazma penceresi ("Adını değiştir…" gibi küçük, odak alan Window). Ctrl+Enter = gönder, Esc = kapat.
func cevap_ac(mid: String) -> void:
	var m := _mudur_bul(mid)
	if m.is_empty() or claude_url_of(String(m.get("local_id", ""))) == "":
		return
	cevap_kapat()
	_cevap_mid = mid
	var w2 := Window.new()
	w2.title = Dil.t("Claude'a cevap yaz")
	w2.visible = false
	w2.size = Vector2i(360, 250)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	et.text = Dil.t("Claude'a cevap · %s") % String(m.get("ad", m.get("title", "")))
	et.position = Vector2(16, 10)
	et.size = Vector2(328, 22)
	et.clip_text = true
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var te := TextEdit.new()
	te.position = Vector2(14, 38)
	te.size = Vector2(332, 118)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.placeholder_text = Dil.t("Cevabını yaz…")
	te.add_theme_font_override("font", Yazi.font())
	te.add_theme_font_size_override("font_size", 14)
	te.add_theme_color_override("font_color", Color.WHITE)
	te.add_theme_color_override("caret_color", Color.WHITE)
	te.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	te.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	te.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed:
			if ev.keycode == KEY_ESCAPE:
				te.accept_event()
				cevap_kapat()
			elif (ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER) and (ev.ctrl_pressed or ev.meta_pressed):   # macOS: Cmd+Enter
				te.accept_event()
				cevap_onayla(te.text))
	pn.add_child(te)
	var ip := Label.new()
	ip.text = Dil.t("%s: panoya kopyala ve Claude'da aç · Esc: vazgeç") % PlatformYol.kisayol("Enter")
	ip.position = Vector2(16, 160)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	var ip2 := Label.new()
	ip2.text = Dil.t("Enter'a Overtime basmaz: göndermeyi sen onaylarsın.")
	ip2.position = Vector2(16, 176)
	ip2.add_theme_font_override("font", Yazi.font())
	ip2.add_theme_font_size_override("font_size", 11)
	ip2.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip2)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Gönder") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 172, 202)
		b.size = Vector2(160, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): cevap_onayla(te.text))
		else:
			b.pressed.connect(cevap_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			cevap_kapat())
	w2.close_requested.connect(cevap_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 200)
	if DisplayServer.get_name() != "headless":
		pos = get_window().position + Vector2i(int(30.0 * olcek), int(200.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 364), clampi(pos.y, ur.position.y + 4, ur.end.y - 254))
	w2.position = pos
	w2.show()
	_cevap_w = w2
	_cevap_te = te
	te.grab_focus.call_deferred()

func cevap_onayla(metin: String) -> void:
	var mid := _cevap_mid
	if metin.strip_edges() == "":
		return   # boş cevap gönderilmez; pencere açık kalır
	cevap_kapat()
	claude_gonder(mid, metin)

func cevap_kapat() -> void:
	if _cevap_w != null and is_instance_valid(_cevap_w):
		_cevap_w.queue_free()
	_cevap_w = null
	_cevap_te = null

# ---------------------------------------------------------------- ad değiştirme (odak alan tek yer)
var _isim_le: LineEdit = null
var _isim_bolum := ""
var _isim_anahtar := ""

func _kat_adi_of(mid: String) -> String:
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return String(f.get("name", ""))
	return ""

func _isim_stil(renk: Color, kenar: Color, kose := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.set_corner_radius_all(kose)
	sb.set_border_width_all(1)
	sb.border_color = kenar
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

## Küçük metin kutusu (ayrı, odak alabilen pencere). wid boşsa müdürün (şirketin) adı, doluysa çalışan tipinin adı.
func isim_degistir_ac(mid: String, wid := "") -> void:
	var m := _mudur_bul(mid)
	if m.is_empty():
		return
	isim_kapat()
	var mevcut := ""
	var aciklama := ""
	if wid == "":
		_isim_bolum = "mudur"
		_isim_anahtar = _kat_adi_of(mid)
		mevcut = String(m.get("temel_ad", m.get("ad", "")))
		aciklama = Dil.t("Müdürün adı · %s") % _isim_anahtar
	else:
		var w := {}
		for x in m.get("workers", []):
			if String(x.get("id", "")) == wid:
				w = x
		if w.is_empty():
			return
		_isim_bolum = "isci"
		_isim_anahtar = Isimler.isci_anahtar(String(w.get("type", "")))
		mevcut = String(w.get("ad", ""))
		aciklama = Dil.t("Çalışanın adı · %s") % Sprites.unvan(String(w.get("type", "")))
	var w2 := Window.new()
	w2.title = Dil.t("Overtime · Adını değiştir")
	w2.visible = false
	w2.size = Vector2i(320, 142)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	et.text = aciklama
	et.position = Vector2(16, 10)
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var le := LineEdit.new()
	le.text = mevcut
	le.position = Vector2(14, 38)
	le.size = Vector2(292, 34)
	le.max_length = 28
	le.select_all_on_focus = true
	le.add_theme_font_override("font", Yazi.font())
	le.add_theme_font_size_override("font_size", 16)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("caret_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	le.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	le.text_submitted.connect(func(t: String): isim_onayla(t))
	le.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			isim_kapat())
	pn.add_child(le)
	var ip := Label.new()
	ip.text = Dil.t("Enter: kaydet · Esc: vazgeç · boş bırak: varsayılan ad")
	ip.position = Vector2(16, 76)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Tamam") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 152, 98)
		b.size = Vector2(140, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): isim_onayla(le.text))
		else:
			b.pressed.connect(isim_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			isim_kapat())
	w2.close_requested.connect(isim_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 220)
	if DisplayServer.get_name() != "headless":
		var win := get_window()
		pos = win.position + Vector2i(int(60.0 * olcek), int(220.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 324), clampi(pos.y, ur.position.y + 4, ur.end.y - 146))
	w2.position = pos
	w2.show()
	_isim_w = w2
	_isim_le = le
	le.grab_focus.call_deferred()

func isim_onayla(metin: String) -> void:
	if _isim_anahtar == "":
		isim_kapat()
		return
	Isimler.kaydet(_ayar_yol, _isim_bolum, _isim_anahtar, metin)
	isim_kapat()
	veri_ver(_veri)

## v10.2: "Rolü değiştir…": müdürün şerit etiketi (kullanıcı katmanı; OFIS_TEST'te test dosyası). Boş = otomatik.
func rol_degistir_ac(mid: String) -> void:
	var m := _mudur_bul(mid)
	var lid := String(m.get("local_id", ""))
	if m.is_empty() or lid == "":
		return
	_metin_ac(Dil.t("Overtime · Rolü değiştir"), Dil.t("Rolü değiştir"), String(m.get("serit", "")), Dil.t("Boş bırak: otomatik"),
			func(t: String): rol_kaydet(lid, t))

func rol_kaydet(local_id: String, etiket: String) -> void:
	Okuyucu.serit_kaydet(local_id, etiket.strip_edges())   # AyarKaynak.surum++ -> okuyucu.tara() ayarı tazeler
	veri_ver(_veri)

func isim_kapat() -> void:
	if _isim_w != null and is_instance_valid(_isim_w):
		_isim_w.queue_free()
	_isim_w = null
	_isim_le = null
	_isim_anahtar = ""

# ---------------------------------------------------------------- v9.6: kat / oturum düzenleme menüleri + metin penceresi
static func _alt_kat_mi(f: Dictionary) -> bool:
	var g := String(f.get("grup", ""))
	return g != "" and g != String(f.get("name", ""))

static func _ana_kat_mi(f: Dictionary) -> bool:
	var g := String(f.get("grup", ""))
	return g != "" and g == String(f.get("name", ""))

## Kat sağ tık menüsü öğeleri.
func _kat_menu_ogeleri(key: String) -> void:
	var f := _floor_bul(key)
	if f.is_empty():
		return
	_menu_ogeler.append({"ad": Dil.t("Kat adını değiştir…"), "eylem": "katad"})
	if not _altina_adaylari(key).is_empty():
		_menu_ogeler.append({"ad": Dil.t("Şunun altına al  ›"), "eylem": "altm"})
	if _alt_kat_mi(f):
		_menu_ogeler.append({"ad": Dil.t("Ayrı kat yap"), "eylem": "ayri"})
	_menu_ogeler.append({"ad": Dil.t("Ofisini düzenle…"), "eylem": "duzenle"})

const MENU_ALT_MAX := 14   ## alt menüde en çok bu kadar kat adı (pencere 660 px)

## "Şunun altına al" adayları: kendisi ve bir ana kat olan kat başka katın altına alınmaz; alt katlar aday değil.
func _altina_adaylari(key: String) -> Array:
	var f := _floor_bul(key)
	var out: Array = []
	if f.is_empty() or _ana_kat_mi(f):
		return out
	for g in _veri.get("floors", []):
		if String(g.get("key", "")) == key or _alt_kat_mi(g) or String(g.get("name", "")) == String(f.get("grup", "")):
			continue
		out.append(String(g.get("name", "")))
	return out

## "Başka kata taşı" adayları: oturumun şimdiki katı hariç diğer kat adları.
func _tasima_adaylari(mid: String) -> Array:
	var simdiki := _kat_adi_of(mid)
	var out: Array = []
	for g in _veri.get("floors", []):
		var ad := String(g.get("name", ""))
		if ad != simdiki:
			out.append(ad)
	return out

## v9.6.2: "Başka kat… (adını yaz)" ve test kancaları. Ad büyük/küçük harf duyarsız var olan bir kata eşlenir.
func _kat_adi_bul(ad: String) -> String:
	ad = ad.strip_edges().to_lower()
	if ad == "":
		return ""
	for g in _veri.get("floors", []):
		if String(g.get("name", "")).to_lower() == ad:
			return String(g.get("name", ""))
	return ""

func baska_kata_tasi(mid: String, yazilan: String) -> void:
	yazilan = yazilan.strip_edges()
	if yazilan == "":
		return
	var var_ad := _kat_adi_bul(yazilan)
	if var_ad != "":
		oturum_tasi(mid, var_ad)
	else:
		yeni_kata_tasi(mid, yazilan)   # yoksa "Yeni kat…" ile aynı

func baska_kata_altina(kat_key: String, yazilan: String) -> void:
	var var_ad := _kat_adi_bul(yazilan)
	if var_ad == "" or not var_ad in _altina_adaylari(kat_key):
		_ipucu(Dil.t("Overtime — Kat"), Dil.t("\"%s\" adında uygun bir kat yok.") % yazilan.strip_edges())
		return
	kati_altina_al(kat_key, var_ad)

## Kat adı penceresi (panel "Değiştir…" düğmesi de bunu çağırır). YALNIZ kullanıcı tıklamasıyla.
func kat_ad_sor(kat_key: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return
	var ad := String(f.get("name", ""))
	_metin_ac(Dil.t("Overtime · Kat adı"), Dil.t("Kat adı · %s") % ad, ad, Dil.t("Enter: kaydet · Esc: vazgeç · boş bırak: otomatik ad"),
			func(t: String): kat_adi_ayarla(kat_key, t))

## Katın adını kullanıcı katmanına yazar: kat_ad_elle {ilk ad: yeni ad}. Boş / ilk adla aynı = kaydı sil (otomatiğe dön). Hemen taranır.
## Dönüş: false = ad çakışması / kat yok / değişiklik yok.
func kat_adi_ayarla(kat_key: String, yeni: String) -> bool:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return false
	var ad := String(f.get("name", ""))
	yeni = yeni.strip_edges()
	var elle := AyarKaynak.sozluk("kat_ad_elle")
	var ilk := ad
	for k in elle:
		if String(elle[k]) == ad:
			ilk = String(k)
			break
	var hedef_ad := ilk if (yeni == "" or yeni == ilk) else yeni
	if hedef_ad == ad:
		return false
	for g in _veri.get("floors", []):
		if String(g.get("key", "")) != kat_key and String(g.get("name", "")) == hedef_ad:
			_ipucu(Dil.t("Overtime — Kat adı"), Dil.t("\"%s\" adında bir kat zaten var.") % hedef_ad)
			return false
	if hedef_ad == ilk:
		AyarKaynak.kullanici_yaz("kat_ad_elle", ilk, null)
	else:
		AyarKaynak.kullanici_yaz("kat_ad_elle", ilk, hedef_ad)
	# okuyucuda anahtar = ad: açık ofis/detay yeni adla sürsün (taramadan ÖNCE; yoksa veri_ver kat yok sanıp plazaya atar)
	if _kat_key == kat_key and String(f.get("key", "")) == ad:
		_kat_key = hedef_ad
	_tara()
	return true

## Katı başka katın altına al: gruplar {ana: [alt…]} TAM liste yazılır; önce başka gruplardan çıkarılır.
func kati_altina_al(kat_key: String, ana_ad: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty() or ana_ad == "":
		return
	var ad := String(f.get("name", ""))
	var g := AyarKaynak.sozluk("gruplar")
	for k in g:
		if String(k) != ana_ad and g[k] is Array and ad in (g[k] as Array):
			AyarKaynak.kullanici_yaz("gruplar", String(k), (g[k] as Array).filter(func(x): return String(x) != ad))
	var l: Array = (g[ana_ad] as Array).duplicate() if g.get(ana_ad) is Array else []
	if not ad in l:
		l.append(ad)
	AyarKaynak.kullanici_yaz("gruplar", ana_ad, l)
	_tara()

## Alt katı ayrı kat yap: bulunduğu grup listesinden çıkar (TAM liste yeniden yazılır).
func kati_ayri_yap(kat_key: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return
	var ad := String(f.get("name", ""))
	var g := AyarKaynak.sozluk("gruplar")
	var bulundu := false
	for k in g:
		if g[k] is Array and ad in (g[k] as Array):
			AyarKaynak.kullanici_yaz("gruplar", String(k), (g[k] as Array).filter(func(x): return String(x) != ad))
			bulundu = true
	if not bulundu and String(f.get("grup", "")) != "":
		AyarKaynak.kullanici_yaz("gruplar", String(f["grup"]), [])
	_tara()

## Oturumu bir kata taşı: oturum_sirket {oturum kimliğinin ilk 8 karakteri: kat adı}. kat boş = otomatiğe dön (eşlemeyi kaldır).
func oturum_tasi(mid: String, kat: String) -> void:
	var anahtar := mid.substr(0, 8)
	if anahtar == "":
		return
	kat = kat.strip_edges()
	AyarKaynak.kullanici_yaz("oturum_sirket", anahtar, null if kat == "" else kat)
	_tara()   # detaydaki oturum yeni katla sürer (veri_ver)

## "Yeni kat…": oturumu henüz olmayan bir kat adına taşır.
func yeni_kat_sor(mid: String) -> void:
	_metin_ac(Dil.t("Overtime · Yeni kat"), Dil.t("Yeni kat adı"), "", Dil.t("Enter: taşı · Esc: vazgeç"),
			func(t: String): yeni_kata_tasi(mid, t))

## Yeni (henüz olmayan) kat adı: okuyucunun otomatik proje adı bu adı ezmesin diye kat_ad_elle {ad: ad} ile korunur (v9.2 otomatik ad, v9.6 elle ad kuralı).
func yeni_kata_tasi(mid: String, ad: String) -> void:
	ad = ad.strip_edges()
	if ad == "":
		return
	var var_mi := false
	for g in _veri.get("floors", []):
		if String(g.get("name", "")) == ad:
			var_mi = true
	if not var_mi and not AyarKaynak.sozluk("kat_ad_elle").has(ad):
		AyarKaynak.kullanici_yaz("kat_ad_elle", ad, ad)
	oturum_tasi(mid, ad)

func _ipucu(baslik: String, metin: String) -> void:
	if _geri_yol != null:
		_geri_yol.ipucu_goster(baslik, metin)

## Genel küçük metin penceresi ("Adını değiştir…" gibi: odak alan Window, Enter/Esc). cb(metin) onayda çağrılır.
func _metin_ac(pencere_baslik: String, aciklama: String, ilk: String, ipucu: String, cb: Callable) -> void:
	_metin_kapat()
	_metin_cb = cb
	var w2 := Window.new()
	w2.title = pencere_baslik
	w2.visible = false
	w2.size = Vector2i(320, 142)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	et.text = aciklama
	et.position = Vector2(16, 10)
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var le := LineEdit.new()
	le.text = ilk
	le.position = Vector2(14, 38)
	le.size = Vector2(292, 34)
	le.max_length = 28
	le.select_all_on_focus = true
	le.add_theme_font_override("font", Yazi.font())
	le.add_theme_font_size_override("font_size", 16)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("caret_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	le.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	le.text_submitted.connect(func(t: String): metin_onayla(t))
	le.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_metin_kapat())
	pn.add_child(le)
	var ip := Label.new()
	ip.text = ipucu
	ip.position = Vector2(16, 76)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Tamam") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 152, 98)
		b.size = Vector2(140, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): metin_onayla(le.text))
		else:
			b.pressed.connect(_metin_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_metin_kapat())
	w2.close_requested.connect(_metin_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 220)
	if DisplayServer.get_name() != "headless":
		pos = get_window().position + Vector2i(int(60.0 * olcek), int(220.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 324), clampi(pos.y, ur.position.y + 4, ur.end.y - 146))
	w2.position = pos
	w2.show()
	_metin_w = w2
	_metin_le = le
	le.grab_focus.call_deferred()

func metin_onayla(metin: String) -> void:
	var cb := _metin_cb
	_metin_kapat()
	if cb.is_valid():
		cb.call(metin)

func _metin_kapat() -> void:
	if _metin_w != null and is_instance_valid(_metin_w):
		_metin_w.queue_free()
	_metin_w = null
	_metin_le = null
	_metin_cb = Callable()

# ---------------------------------------------------------------- v9.6: ofis başlığında "✎ Düzenle" düğmesi
## Üç pencere düğmesinin (y 10–38) altında; başlık plakalarıyla kesişirse yalnız simge, yine kesişirse plakaların altına iner.
func _duzenle_dugme_r() -> Rect2:
	var r := Rect2(W - 104.0, 42.0, 96.0, 24.0)
	if _ofis != null and "_plaka_rect" in _ofis:
		var pr: Rect2 = (_ofis._plaka_rect as Rect2).grow(4.0)
		if r.intersects(pr):
			r = Rect2(W - 32.0, 42.0, 24.0, 24.0)
		if r.intersects(pr):
			r.position.y = pr.end.y + 2.0
	return r

func _duzenle_dugme_at(p: Vector2) -> bool:
	return gorunum == "ofis" and _plaza != null and not _menu_acik and not _lejant_acik and not _hosgeldin_acik and _duzenle_dugme_r().grow(2.0).has_point(p)

func _duzenle_dugme_ciz() -> void:
	var r := _duzenle_dugme_r()
	var hv := _dugme_hover == "duzenle"
	var bg := Color("3a4670") if hv else Yazi.KOYU
	Yazi.kutu(_ust, r, bg, 7.0, Color("9fb4ff") if hv else Color(1, 1, 1, 0.5), 1.5)
	if r.size.x > 40.0:
		Yazi.yaz_orta(_ust, Dil.t("✎ Düzenle"), r.get_center(), 12, Color.WHITE, bg)
	else:
		Yazi.yaz_orta(_ust, "✎", r.get_center(), 13, Color.WHITE, bg)

# ---------------------------------------------------------------- v9.6: hoş geldin kartı (ilk açılış)
const HOSGELDIN_SATIRLAR := [
	"Her Claude Code projen bir kat.",   # dil: yok (kullanımda Dil.t)
	"Biri seni beklerse kehribar yanar.",   # dil: yok (kullanımda Dil.t)
	"Kata tıkla = ofis, kişiye tıkla = ayrıntı.",   # dil: yok (kullanımda Dil.t)
	"Sağ tık = düzenle. Kaybolursan: tepsi simgesi ya da ekranın sağ alt köşesi.",   # dil: yok (kullanımda Dil.t)
]
var hosgeldin_r := Rect2()   ## test: son çizilen kart dikdörtgeni

## Yalnız ilk açılışta; testte yalnız OFIS_HOSGELDIN=1 ise.
func _hosgeldin_gerek() -> bool:
	if hosgeldin_goruldu:
		return false
	if test:
		return OS.get_environment("OFIS_HOSGELDIN") == "1"
	return true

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

func _hosgeldin_ciz() -> void:
	var pw := 360.0
	var bw := pw - 44.0
	var satirlar: Array = []
	var govde_h := 0.0
	for m in HOSGELDIN_SATIRLAR:
		var sl: Array = Yazi.sar(Dil.t(String(m)), 13, bw - 16.0, 3)
		satirlar.append(sl)
		govde_h += sl.size() * Yazi.yuk(13) + 9.0
	var ph := 22.0 + Yazi.yuk(19) + 14.0 + govde_h + 8.0 + 36.0 + 20.0
	var r := Rect2(Vector2((W - pw) * 0.5, maxf(20.0, (H - ph) * 0.5 - 30.0)), Vector2(pw, ph))
	hosgeldin_r = r
	Yazi.kutu(_ust, r, Yazi.KAGIT, 12.0, Color("2a2433"), 2.0)
	var x := r.position.x + 22.0
	var y := r.position.y + 20.0
	Yazi.yaz(_ust, Dil.t("Overtime'a hoş geldin"), Vector2(x, y), 19, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	y += Yazi.yuk(19) + 14.0
	for sl in satirlar:
		Yazi.kutu(_ust, Rect2(x, y + Yazi.yuk(13) * 0.5 - 3.0, 6, 6), Color("c27a10"), 3.0)
		for li in (sl as Array).size():
			Yazi.yaz(_ust, String(sl[li]), Vector2(x + 16.0, y), 13, Yazi.KAGIT_YAZI, Yazi.KAGIT)
			y += Yazi.yuk(13)
		y += 9.0
	y += 8.0
	_hg_tamam_r = Rect2(x, y, 110.0, 36.0)
	_hg_lejant_r = Rect2(x + 122.0, y, bw - 122.0, 36.0)
	var h1 := _dugme_hover == "hg_tamam"
	var h2 := _dugme_hover == "hg_lejant"
	var b1 := Color("ffe27a") if h1 else Color("ffd23f")
	Yazi.kutu(_ust, _hg_tamam_r, b1, 8.0, Color("2a2433"), 1.5)
	Yazi.yaz_orta(_ust, Dil.t("Tamam"), _hg_tamam_r.get_center(), 14, Yazi.MUREKKEP, b1)
	var b2 := Color("3a4670") if h2 else Yazi.KOYU
	Yazi.kutu(_ust, _hg_lejant_r, b2, 8.0, Color(1, 1, 1, 0.5), 1.5)
	Yazi.yaz_orta(_ust, Dil.t("Nasıl okunur?"), _hg_lejant_r.get_center(), 14, Color.WHITE, b2)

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

## Arkada görünen 3B sahne: plaza ("plaza", "puantaj") ya da ofis ("ofis", "detay"); kariyer kartı açıldığı görünümün sahnesini korur.
func _arka(g: String) -> String:
	if g == "plaza" or g == "puantaj":
		return "plaza"
	if g == "kariyer":
		return _arka(_kariyer_kaynak)
	if g == "ekip":
		return _arka(_ekip_kaynak)
	if g == "brifing":
		return _arka(_brifing_kaynak)
	return "ofis"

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

func _gecis_yap(f: Callable) -> void:
	if _gecis:
		return
	_gecis = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.08)
	tw.tween_callback(f)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	tw.tween_callback(func(): _gecis = false)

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

## v10.4 E7: tanılama metni (kişisel veri yok; Tanilama.metin). Pano yalnız kullanıcı tıklamasıyla yazılır; OFIS_TEST'te pano YOK, yalnız metin üretilir.
func tanilama_metni() -> String:
	return Tanilama.metin(_veri, {"surum": Tanilama.UYGULAMA_SURUMU, "mod": mod, "plaza_gorunum": plaza_gorunum, "dil": Dil.kod})

func tanilama_kopyala() -> String:
	var m := tanilama_metni()
	if OS.get_environment("OFIS_TEST") != "1":
		DisplayServer.clipboard_set(m)
	return m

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

## v10.4 (hata 3): çıkışta (kapat, --quit-after, pencere kapatma) arka iş parçacıkları betikler boşaltılmadan önce durdurulur/beklenir.
func _exit_tree() -> void:
	if puantaj != null:
		puantaj.kapat()
	if _tarama_gorev >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarama_gorev)
		_tarama_gorev = -1

# ---------------------------------------------------------------- girdi
func _notification(what: int) -> void:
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

## Düğme dizilimi [{kod, etiket, ikon, rect}]. Plazada beş ETİKETLİ düğme (Şerit, Bildirim, Sabitle, küçült, kapat);
## ofis/detayda yalnız simgeli üç düğme (başlık plakası ile çakışmasın).
func _dugmeler() -> Array:
	var liste: Array = []
	if _plaza == null:
		return liste
	var o: Vector2 = _plaza.dugme_konum() if gorunum == "plaza" else _ofis.dugme_konum()
	if gorunum == "plaza":
		var spec := [["serit", Dil.t("Şerit"), "serit"], ["bildirim", Dil.t("Bildirim"), "zil"], ["puantaj", Dil.t("Puantaj"), "cubuk"], ["ekip", Dil.t("Ekip"), "agac"], ["pin", Dil.t("Sabitle"), "pin"], ["min", "", "min"], ["x", "", "x"]]
		var gen: Array = []
		var top := 0.0
		# v10.2b: "Ekip" eklenince satır 420 px'e sığmayabilir (EN etiketleri daha uzun): sığana dek sırayla Sabitle, Şerit, Bildirim etiketsiz (yalnız simge; ipucu duruyor)
		var sira_at := ["pin", "serit", "bildirim"]
		while true:
			gen.clear()
			top = 4.0 * (spec.size() - 1)
			for sp in spec:
				var w := BTN if String(sp[1]) == "" else 28.0 + Yazi.olc(String(sp[1]), 13) + 10.0
				gen.append(w)
				top += w
			if top <= W - 8.0 or sira_at.is_empty():
				break
			var at_kod: String = sira_at.pop_front()
			for sp in spec:
				if String(sp[0]) == at_kod:
					sp[1] = ""
		var x0 := clampf(o.x + 96.0 - top, 4.0, W - top - 4.0)
		var by := _dugme_satir_y(Rect2(x0, o.y, top, BTN))
		for i in spec.size():
			liste.append({"kod": spec[i][0], "etiket": spec[i][1], "ikon": spec[i][2], "rect": Rect2(Vector2(x0, by), Vector2(gen[i], BTN))})
			x0 += float(gen[i]) + 4.0
	else:
		for i in 3:
			var kod: String = ["min", "pin", "x"][i]
			liste.append({"kod": kod, "etiket": "", "ikon": kod, "rect": Rect2(o + Vector2(i * (BTN + 4.0), 0), Vector2(BTN, BTN))})
	return liste

var ipucu_rect := Rect2()   ## test: son çizilen düğme ipucu plakası

## v9.5: hover düğme sırası "OVERTIME" neon tabelasını örtmesin. Varsayılan konum neonla kesişiyorsa sıra neonun üstüne (sığmazsa altına) alınır.
func _dugme_satir_y(row: Rect2) -> float:
	var nr := Rect2()
	if _plaza != null and _plaza.has_method("tabela_rect"):
		nr = _plaza.tabela_rect()
	if nr.size.x <= 0.0:
		return row.position.y
	var yasak := nr.grow(6.0)
	if not row.intersects(yasak):
		return row.position.y
	var yu := yasak.position.y - BTN - 2.0
	if yu >= 4.0:
		return yu
	return minf(yasak.end.y + 2.0, H - BTN - 4.0)

func _dugme_at(p: Vector2) -> String:
	if _dugme_goster <= 0.0:
		return ""
	for d in _dugmeler():
		if (d["rect"] as Rect2).grow(2).has_point(p):
			return String(d["kod"])
	return ""

func _ipucu_metni(kod: String) -> String:
	match kod:
		"serit": return Dil.t("Şerit modu: ekranın üstünde tek satır. Tam ekran oyunda bile görünür, tıklamayı geçirir.")
		"bildirim": return Dil.t("Yalnız bildirim: bina gizlenir; bir şey olunca köşede kart ve ses gelir.")
		"puantaj": return Dil.t("Puantaj: Mesai Defteri. Bugün, bu hafta, bu ay ekip kaç saat çalıştı, sen ne kadar, kim öne çıktı. Lobideki tabelaya da tıklayabilirsin.")
		"ekip": return Dil.t("Ekip: seçili katın üretim zinciri. Direktör, şeritler, işçiler ve arşiv bir ağaçta.")
		"pin": return Dil.t("Sabitle (hep üstte): açıkken bina diğer pencerelerin önünde kalır. Şu an: %s.") % (Dil.t("AÇIK") if hep_ustte else Dil.t("KAPALI"))
		"min": return Dil.t("Küçült: pencereyi görev çubuğuna indirir.")
		"x": return Dil.t("Kapat: Overtime uygulamasından çıkar.")
	return ""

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

func _ustte_degistir() -> void:
	hep_ustte = not hep_ustte
	if DisplayServer.get_name() != "headless" and _ust_uygula_mi():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte)
	_ayar_kaydet() if not test else null
	_ust.queue_redraw()

# ---------------------------------------------------------------- menü
## Sağ tık hedefi: {mid, wid} ya da {} (kişi, oturum kartı; detayda açık oturum).
func _baglam(p: Vector2) -> Dictionary:
	if _plaza == null:
		return {}
	if gorunum == "detay":
		var dh: Dictionary = _detay.hedef_at(p)
		return {"mid": _mid, "wid": String(dh.get("wid", "")) if String(dh.get("tip", "")) == "isci" else ""}
	if gorunum == "puantaj" or gorunum == "kariyer" or gorunum == "duzenle" or gorunum == "ekip" or gorunum == "brifing":
		return {}
	var h: Dictionary = _sahne().hedef_at(p)
	var tip := String(h.get("tip", ""))
	if tip == "kisi" or tip == "kart":
		return {"mid": String(h.get("mid", "")), "wid": String(h.get("wid", ""))}
	if tip == "kat" and gorunum == "plaza":   # v9.6: plazada kat üstüne sağ tık
		return {"kat": String(h.get("kat_key", ""))}
	return {}

func menu_ac(p: Vector2, alt := "") -> void:
	_menu_ogeler.clear()
	_menu_alt = alt
	_menu_nokta = p
	var b := _baglam(p) if alt == "" else {}
	if alt == "":
		_menu_mid = String(b.get("mid", ""))
		_menu_kat = String(b.get("kat", ""))
		if _menu_kat == "" and _menu_mid != "":
			_menu_kat = _kat_key_of(_menu_mid, "")
		if _menu_kat == "" and gorunum in ["ofis", "detay"]:
			_menu_kat = _kat_key
	if alt == "altina":
		_menu_ogeler.append({"ad": Dil.t("Hangi katın altına?"), "baslik": true, "eylem": ""})
		var an := _menu_hedefler.size() if _menu_hedefler.size() <= MENU_ALT_MAX else MENU_ALT_MAX - 1
		for i in an:
			_menu_ogeler.append({"ad": String(_menu_hedefler[i]), "eylem": "altina:%d" % i})
		if _menu_hedefler.size() > MENU_ALT_MAX:
			_menu_ogeler.append({"ad": Dil.t("Başka kat… (adını yaz)"), "eylem": "altina_baska"})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "tasi":
		_menu_ogeler.append({"ad": Dil.t("Hangi kata taşınsın?"), "baslik": true, "eylem": ""})
		var tn := _menu_hedefler.size() if _menu_hedefler.size() <= MENU_ALT_MAX else MENU_ALT_MAX - 1
		for i in tn:
			_menu_ogeler.append({"ad": String(_menu_hedefler[i]), "eylem": "tasi:%d" % i})
		if _menu_hedefler.size() > MENU_ALT_MAX:
			_menu_ogeler.append({"ad": Dil.t("Başka kat… (adını yaz)"), "eylem": "tasi_baska"})
		_menu_ogeler.append({"ad": Dil.t("Yeni kat…"), "eylem": "tasi_yeni"})
		if AyarKaynak.sozluk("oturum_sirket").has(_menu_mid.substr(0, 8)):
			_menu_ogeler.append({"ad": Dil.t("Otomatik (eşlemeyi kaldır)"), "eylem": "tasi_oto"})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "" and b.has("kat"):
		_kat_menu_ogeleri(_menu_kat)
	if alt == "" and b.is_empty() and gorunum == "ofis" and _menu_kat != "":
		_menu_ogeler.append({"ad": Dil.t("Ofisini düzenle…"), "eylem": "duzenle"})
	if alt == "" and (b.has("kat") or (b.has("mid") and not _mudur_bul(String(b["mid"])).is_empty())) and _menu_kat != "":
		_menu_ogeler.append({"ad": Dil.t("Ekip ağacı"), "eylem": "ekip:%s" % _menu_kat})   # v10.2b
	if alt == "dil":
		var dk := "en" if Dil.en_mi() else "tr"
		_menu_ogeler.append({"ad": "Language / Dil", "baslik": true, "eylem": ""})   # dil: yok
		_menu_ogeler.append({"ad": "English", "eylem": "dil:en", "secili": dk == "en"})
		_menu_ogeler.append({"ad": "Türkçe", "eylem": "dil:tr", "secili": dk == "tr"})   # dil: yok
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "gorunum":
		for i in PLAZA_GORUNUMLER.size():
			_menu_ogeler.append({"ad": Dil.t(PLAZA_GORUNUM_AD[i]), "eylem": "pg:%s" % PLAZA_GORUNUMLER[i], "secili": plaza_gorunum == PLAZA_GORUNUMLER[i]})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "" and b.has("mid") and not _mudur_bul(String(b["mid"])).is_empty():
		var bm := _mudur_bul(String(b["mid"]))
		_menu_ogeler.append({"ad": Dil.t("Adını değiştir…"), "eylem": "isim:%s:%s" % [b["mid"], b["wid"]]})
		if String(b["wid"]) == "" and String(bm.get("local_id", "")) != "":   # v10.2: rol (şerit etiketi) elle
			_menu_ogeler.append({"ad": Dil.t("Rolü değiştir…"), "eylem": "rol:%s" % b["mid"]})
		if String(b["wid"]) == "":   # v9.6: oturumu başka kata taşı
			_menu_ogeler.append({"ad": Dil.t("Başka kata taşı  ›"), "eylem": "tasim"})
		var kad := String(bm.get("kisi_ad", bm.get("ad", "")))
		var ktur := "mudur"
		if String(b["wid"]) != "":
			ktur = "isci"
			for kw in bm.get("workers", []):
				if String(kw.get("id", "")) == String(b["wid"]):
					kad = String(kw.get("ad", ""))
		if kad != "":
			_menu_ogeler.append({"ad": Dil.t("Kariyer"), "eylem": "kariyer:%s:%s" % [ktur, kad]})
		if String(b["wid"]) == "" and claude_url_of(String(bm.get("local_id", ""))) != "":
			_menu_ogeler.append({"ad": Dil.t("Claude'a cevap yaz…"), "eylem": "cevap:%s" % b["mid"]})
			_menu_ogeler.append({"ad": Dil.t("Oturumu aç"), "eylem": "ac:%s" % b["mid"]})
		if String(b["wid"]) == "" and String(bm.get("state", "")) == "waiting":
			_menu_ogeler.append({"ad": Dil.t("Boşver (cevap gerekmiyor)"), "eylem": "bosver:%s" % b["mid"]})
	if alt == "":
		if gorunum != "plaza":
			_menu_ogeler.append({"ad": Dil.t("Geri"), "eylem": "geri"})
		if gorunum != "puantaj":
			_menu_ogeler.append({"ad": Dil.t("Puantaj (Mesai Defteri)"), "eylem": "puantaj"})
		_menu_ogeler.append({"ad": Dil.t("Plaza görünümü  ›"), "eylem": "pgm"})
		_menu_ogeler.append({"ad": Dil.t("Hep üstte"), "eylem": "ust", "kutu": true})
		for o in [[1.0, Dil.t("Boyut 1×")], [1.5, Dil.t("Boyut 1,5×")], [2.0, Dil.t("Boyut 2×")]]:
			_menu_ogeler.append({"ad": o[1], "eylem": "olcek:%s" % str(o[0]), "secili": absf(olcek - o[0]) < 0.01})
		_menu_ogeler.append({"ad": Dil.t("Şerit modu"), "eylem": "mod:serit"})
		_menu_ogeler.append({"ad": Dil.t("Yalnız bildirim"), "eylem": "mod:bildirim"})
		_menu_ogeler.append({"ad": "Language / Dil  ›", "eylem": "dilm"})   # dil: yok (iki dilli etiket)
		_menu_ogeler.append({"ad": Dil.t("Lejant"), "eylem": "lejant"})
		_menu_ogeler.append({"ad": Dil.t("Kapat"), "eylem": "kapat"})
	var mw := MENU_W
	var mh := _menu_ogeler.size() * MENU_SATIR + 12.0
	_menu_pos = Vector2(clampf(p.x, 4.0, W - mw - 4.0), clampf(p.y, 4.0, H - mh - 4.0))
	for i in _menu_ogeler.size():
		_menu_ogeler[i]["rect"] = Rect2(_menu_pos + Vector2(6, 6 + i * MENU_SATIR), Vector2(mw - 12, MENU_SATIR))
	_menu_acik = true
	_menu_hover = -1
	_ust.queue_redraw()
	_poli_iste()

func _menu_calistir(e: String) -> void:
	if e == "pgm":
		menu_ac(_menu_nokta, "gorunum")
	elif e == "dilm":
		menu_ac(_menu_nokta, "dil")
	elif e.begins_with("dil:"):
		dil_ayarla(e.substr(4))
	elif e == "anamenu":
		menu_ac(_menu_nokta)
	elif e == "katad":
		kat_ad_sor(_menu_kat)
	elif e == "altm":
		_menu_hedefler = _altina_adaylari(_menu_kat)
		menu_ac(_menu_nokta, "altina")
	elif e.begins_with("altina:"):
		var ai := int(e.substr(7))
		if ai >= 0 and ai < _menu_hedefler.size():
			kati_altina_al(_menu_kat, String(_menu_hedefler[ai]))
	elif e == "ayri":
		kati_ayri_yap(_menu_kat)
	elif e == "duzenle":
		duzenle_ac(_menu_kat)
	elif e == "tasim":
		_menu_hedefler = _tasima_adaylari(_menu_mid)
		menu_ac(_menu_nokta, "tasi")
	elif e.begins_with("tasi:"):
		var ti := int(e.substr(5))
		if ti >= 0 and ti < _menu_hedefler.size():
			oturum_tasi(_menu_mid, String(_menu_hedefler[ti]))
	elif e == "tasi_yeni":
		yeni_kat_sor(_menu_mid)
	elif e == "tasi_baska":
		var mid_t := _menu_mid
		_metin_ac(Dil.t("Overtime · Başka kat"), Dil.t("Kat adı (var olan ya da yeni)"), "", Dil.t("Enter: taşı · Esc: vazgeç"),
				func(t: String): baska_kata_tasi(mid_t, t))
	elif e == "altina_baska":
		var kat_t := _menu_kat
		_metin_ac(Dil.t("Overtime · Başka kat"), Dil.t("Hangi katın altına? Kat adı"), "", Dil.t("Enter: altına al · Esc: vazgeç"),
				func(t: String): baska_kata_altina(kat_t, t))
	elif e == "tasi_oto":
		oturum_tasi(_menu_mid, "")
	elif e.begins_with("pg:"):
		plaza_gorunum_ayarla(e.substr(3))
	elif e == "geri":
		geri()
	elif e == "ust":
		_ustte_degistir()
	elif e.begins_with("olcek:"):
		olcek_ayarla(float(e.substr(6)))
	elif e.begins_with("mod:"):
		mod_uygula(e.substr(4))
	elif e.begins_with("isim:"):
		var pr := e.substr(5).split(":")
		isim_degistir_ac(pr[0], pr[1] if pr.size() > 1 else "")
	elif e.begins_with("rol:"):
		rol_degistir_ac(e.substr(4))
	elif e.begins_with("bosver:"):
		bosver(e.substr(7))
	elif e.begins_with("cevap:"):
		cevap_ac(e.substr(6))
	elif e.begins_with("ac:"):
		claude_gonder(e.substr(3), "")
	elif e == "lejant":
		lejant_ac()
	elif e == "puantaj":
		puantaj_ac()
	elif e.begins_with("ekip:"):
		ekip_agaci_ac(e.substr(5))
	elif e.begins_with("kariyer:"):
		var kp := e.substr(8).split(":", true, 1)
		kariyer_ac(kp[1] if kp.size() > 1 else "", kp[0])
	elif e == "kapat":
		kapat()

# ---------------------------------------------------------------- üst katman
func _ust_ciz() -> void:
	if gorunum != "plaza" and gorunum != "duzenle":   # düzenle panelinin kendi "‹ Geri" düğmesi var (ofis_duzenle.gd)
		Yazi.kutu(_ust, _geri_r, Yazi.KOYU, 8.0, Color("9fb4ff") if _dugme_hover == "geri" else Color(1, 1, 1, 0.25), 1.5)
		Yazi.ikon(_ust, "geri", _geri_r.position + Vector2(15, 15), 6.0, Color("cfe0ff"))
		Yazi.yaz(_ust, Dil.t("Geri"), _geri_r.position + Vector2(26, 5), 14, Color.WHITE, Yazi.KOYU)
	if gorunum == "ofis" and not _menu_acik and not _lejant_acik and not _hosgeldin_acik:
		_duzenle_dugme_ciz()
	if _dugme_goster > 0.0 and not _menu_acik and not _lejant_acik and not _hosgeldin_acik:
		var liste := _dugmeler()
		for d in liste:
			var r: Rect2 = d["rect"]
			var kod := String(d["kod"])
			var hv: bool = _dugme_hover == kod
			var bg := Color("c0392b") if (kod == "x" and hv) else (Color("3a4670") if hv else Yazi.KOYU)
			var ic := Color.WHITE
			var kenar := Color(1, 1, 1, 0.5)
			if kod == "pin" and hep_ustte:
				bg = Color("ffe27a") if hv else Color("ffd23f")
				ic = Yazi.MUREKKEP
				kenar = Color("fff1a8")
			Yazi.kutu(_ust, r, bg, 7.0, kenar, 1.5)
			var et := String(d["etiket"])
			if et == "":
				Yazi.ikon(_ust, String(d["ikon"]), r.get_center(), 6.5, ic, bg)
			else:
				Yazi.ikon(_ust, String(d["ikon"]), r.position + Vector2(15, BTN * 0.5), 6.0, ic, bg)
				Yazi.yaz(_ust, et, r.position + Vector2(27, (BTN - Yazi.yuk(13)) * 0.5), 13, ic, bg)
		if _dugme_hover in ["serit", "bildirim", "puantaj", "ekip", "pin", "min", "x"]:
			_ipucu_ciz(liste)
	son_hover_kart_r = Rect2()
	son_hover_kat_r = Rect2()
	son_hover_baslik = ""
	if not _hedef.is_empty() and not _menu_acik and not _lejant_acik and not _hosgeldin_acik \
			and (gorunum != "plaza" or float(Time.get_ticks_msec() - _hedef_t0) >= hover_gecikme_sn * 1000.0):
		_kart_ciz(_hedef)
	if _lejant_acik:
		_lejant_ciz()
	if _hosgeldin_acik:
		_hosgeldin_ciz()
	if _menu_acik:
		_menu_ciz()
	if gorunum == "plaza" and _hata_metni != "" and (_veri.get("floors", []) as Array).is_empty():
		pass
	if konfeti_aktif():
		_konfeti_ciz()

## Düğme ipucu: düğmenin altında koyu plaka (başlık + açıklama).
func _ipucu_ciz(liste: Array) -> void:
	for d in liste:
		if String(d["kod"]) != _dugme_hover:
			continue
		var r: Rect2 = d["rect"]
		var metin := _ipucu_metni(_dugme_hover)
		var kok := metin.split(":", true, 1)
		var baslik := String(kok[0])
		var govde := String(kok[1]).strip_edges() if kok.size() > 1 else ""
		var satirlar: Array = Yazi.sar(govde, 12, 214.0, 4)
		var bw := Yazi.olc(baslik, 13)
		for l in satirlar:
			bw = maxf(bw, Yazi.olc(String(l), 12))
		var cw := bw + 20.0
		var ch := 10.0 + Yazi.yuk(13) + 3.0 + satirlar.size() * Yazi.yuk(12) + 9.0
		var pos := Vector2(clampf(r.get_center().x - cw * 0.5, 4.0, W - cw - 4.0), r.end.y + 8.0)
		if pos.y + ch > H - 4.0:
			pos.y = r.position.y - ch - 8.0
		# v9.5: ipucu neon tabelayı örtmesin: düğmenin altı → üstü → neonun altı sırasıyla ilk uygun yer
		var nr := Rect2()
		if _plaza != null and gorunum == "plaza" and _plaza.has_method("tabela_rect"):
			nr = _plaza.tabela_rect().grow(4.0)
		if nr.size.x > 0.0 and Rect2(pos, Vector2(cw, ch)).intersects(nr):
			for ay in [r.position.y - ch - 8.0, nr.end.y + 4.0, r.end.y + 8.0]:
				var ar := Rect2(Vector2(pos.x, ay), Vector2(cw, ch))
				if ay >= 4.0 and ar.end.y <= H - 4.0 and not ar.intersects(nr):
					pos.y = ay
					break
		ipucu_rect = Rect2(pos, Vector2(cw, ch))
		Yazi.kutu(_ust, Rect2(pos, Vector2(cw, ch)), Yazi.KOYU, 8.0, Color("ffd24a"), 1.5)
		var y := pos.y + 8.0
		Yazi.yaz(_ust, baslik, Vector2(pos.x + 10, y), 13, Color("ffd24a"), Yazi.KOYU)
		y += Yazi.yuk(13) + 3.0
		for l in satirlar:
			Yazi.yaz(_ust, String(l), Vector2(pos.x + 10, y), 12, Color("f2f4fa"), Yazi.KOYU)
			y += Yazi.yuk(12)
		return

func _menu_ciz() -> void:
	var mh := _menu_ogeler.size() * MENU_SATIR + 12.0
	Yazi.kutu(_ust, Rect2(_menu_pos, Vector2(MENU_W, mh)), Yazi.KOYU, 8.0, Color(1, 1, 1, 0.35), 1.5)
	for i in _menu_ogeler.size():
		var o: Dictionary = _menu_ogeler[i]
		var r: Rect2 = o["rect"]
		var bg := Yazi.KOYU
		if i == _menu_hover:
			bg = Color("34406a")
			Yazi.kutu(_ust, r, bg, 5.0)
		if o.get("baslik", false):
			Yazi.yaz(_ust, String(o["ad"]), r.position + Vector2(10, 7), 12, Color(1, 1, 1, 0.55), bg)
			continue
		Yazi.yaz(_ust, String(o["ad"]), r.position + Vector2(10, 5), 14, Color.WHITE, bg)
		if o.get("kutu", false) or o.has("secili"):
			var on: bool = hep_ustte if o.get("kutu", false) else bool(o["secili"])
			var k := Rect2(r.end.x - 26, r.position.y + 7, 16, 16)
			Yazi.kutu(_ust, k, Color("ffd23f") if on else Color(0, 0, 0, 0), 4.0, Color.WHITE, 1.5)
			if on:
				Yazi.ikon(_ust, "tik", k.get_center(), 5.0, Yazi.MUREKKEP)

# Hover kartı: her çizimde güncel veriden çözülür (bayatlamaz).
func _kart_ciz(h: Dictionary) -> void:
	var now := float(_veri.get("now", 0.0))
	var tip := String(h.get("tip", ""))
	var satirlar: Array = []   # {m, px, renk}
	var baslik := ""
	var rozet := ""
	var durum := ""
	var yildiz := false
	var plaza_kart := gorunum == "plaza" and _plaza != null   # v10.1: yalnız plaza görünümünde kat dikdörtgenine göre yerleşir
	var sar_w := 220.0 if plaza_kart else 230.0
	var m: Dictionary = {}
	var w: Dictionary = {}
	if tip == "kisi":
		m = _mudur_bul(String(h.get("mid", "")))
		if String(h.get("wid", "")) != "":
			for x in m.get("workers", []):
				if String(x.get("id", "")) == String(h["wid"]):
					w = x
	if not w.is_empty():
		baslik = String(w.get("ad", "")) if String(w.get("ad", "")) != "" else Sprites.unvan(String(w.get("type", "")))
		rozet = String(w.get("model", ""))
		durum = String(w.get("state", "done"))
		if String(w.get("ad", "")) != "":
			satirlar.append({"m": Sprites.unvan(String(w.get("type", ""))), "px": 11, "renk": Color("ffd24a")})
		for l in Yazi.sar(Yazi.duz(String(w.get("desc", ""))), 12, sar_w, 2):
			satirlar.append({"m": l, "px": 12, "renk": Color("f2f4fa")})
		var started := float(w.get("started", now))
		var dur := (now - started) if durum == "working" else (float(w.get("last_active", now)) - started)
		var lt := Serit.arac_fiil(String(w.get("last_tool", "")), String(w.get("type", "")))
		satirlar.append({"m": Dil.t("%s · %d araç · %s") % [Detay.fmt_dur(dur), int(w.get("tool_count", 0)), lt if lt != "" else "—"], "px": 11, "renk": Color("b8c2dc")})
	elif not m.is_empty():
		baslik = "%s · %s" % [String(m.get("ad", "")), String(m.get("rol", Dil.t("Müdür")))] if String(m.get("ad", "")) != "" else Dil.t("Müdür")
		yildiz = bool(m.get("direktor", false))   # v10.1: "★ Ada · Studio Director"; rozet = müdür modeli (Fable: mor)
		rozet = String(m.get("model", ""))
		durum = String(m.get("state", "idle"))
		for l in Yazi.sar(Yazi.duz(String(m.get("title", ""))), 12, sar_w, 2):
			satirlar.append({"m": l, "px": 12, "renk": Color("f2f4fa")})
		satirlar.append({"m": Dil.t("Son hareket %s önce") % Detay.fmt_dur(now - float(m.get("last_active", now))), "px": 11, "renk": Color("b8c2dc")})
		var ct := String(m.get("current_step", ""))
		if ct != "":
			satirlar.append({"m": Dil.t("Adım: ") + Yazi.duz(ct), "px": 11, "renk": Color("b8c2dc")})
	elif tip == "kat":
		var f := _floor_bul(String(h.get("kat_key", "")))
		if f.is_empty():
			return
		baslik = String(f.get("name", ""))
		var s := Detay.kat_sayilari(f)
		if plaza_kart:   # v10.1: kompakt tek satır (sayılar + ok); tıklama ipucu satırı kalktı
			satirlar.append({"m": Dil.t("%d oturum · %d çalışıyor · %d işçi") % [s["oturum"], s["calisan"], s["isci"]] + " ›", "px": 12, "renk": Color("f2f4fa")})
		else:
			satirlar.append({"m": Dil.t("%d oturum · %d çalışıyor · %d işçi") % [s["oturum"], s["calisan"], s["isci"]], "px": 12, "renk": Color("f2f4fa")})
		if s["bekleyen"] > 0:
			satirlar.append({"m": Dil.t("%d oturum seni bekliyor") % s["bekleyen"], "px": 12, "renk": Color("ffd23f")})
		if not plaza_kart:
			satirlar.append({"m": Dil.t("Tıkla: ofisi aç"), "px": 11, "renk": Color("b8c2dc")})
	else:
		return
	var px_b := 13
	var star_w := 15.0 if yildiz else 0.0   # fontta ★ yok: vektör yıldız çizilir, başlık metni yıldızsız
	var cw := 252.0
	if plaza_kart:   # v10.1: içeriğe göre dar, en fazla 240 px
		var gen := star_w + Yazi.olc(baslik, px_b) + (8.0 + Yazi.olc(rozet.capitalize(), 11) + 10.0 if rozet != "" else 0.0)
		for s0 in satirlar:
			gen = maxf(gen, Yazi.olc(String(s0["m"]), int(s0["px"])))
		cw = clampf(gen + 20.0, 150.0, 240.0)
	var ch := 10.0 + Yazi.yuk(px_b) + 4.0
	if durum != "":
		ch += Yazi.yuk(12) + 8.0
	for s in satirlar:
		ch += Yazi.yuk(int(s["px"])) + 1.0
	ch += 8.0
	var pos := Vector2.ZERO
	if plaza_kart:
		# v10.1: kart hover'lı katın dikdörtgeniyle ASLA kesişmez; imleci takip etmez. Katın üst kenarının 4 px üstü (sol kenar kat plakasıyla hizalı),
		# yer yoksa katın altı. Kişi kartında x kişinin hizasında. Ekrana sığdırılır (yalnız x; y kat dışında kalacak biçimde seçilir).
		var kkey := String(h.get("kat_key", ""))
		var kr: Rect2 = _plaza.kat_rect_tam(kkey)
		var x0 := kr.position.x
		if tip == "kisi" and h.has("rect"):
			x0 = (h["rect"] as Rect2).get_center().x - cw * 0.5
		else:
			var pr: Rect2 = _plaza.plaka_rect(kkey)
			if pr.size.x > 0.0:
				x0 = pr.position.x
		var ust_y := kr.position.y - 4.0 - ch
		var alt_y2 := kr.end.y + 4.0
		var y0 := ust_y
		if ust_y < 4.0:
			if alt_y2 + ch <= H - 4.0:
				y0 = alt_y2
			else:
				y0 = clampf(ust_y, 4.0, H - ch - 4.0)   # ikisi de sığmıyor (olağan dışı küçük pencere): ekrana sığdır
		pos = Vector2(clampf(x0, 4.0, W - cw - 4.0), y0)
		son_hover_kat_r = kr
	else:
		var ap: Vector2 = h.get("nokta", _mouse)
		pos = Vector2(ap.x - cw * 0.5, ap.y - ch - 18.0)
		if pos.y < 46.0:
			var alt_y: float = (h["rect"] as Rect2).end.y if h.has("rect") else ap.y + 40.0
			pos.y = alt_y + 12.0
		pos.x = clampf(pos.x, 4.0, W - cw - 4.0)
		pos.y = clampf(pos.y, 4.0, H - ch - 4.0)
	var kenar := Color("ffd24a") if tip == "kat" else Color("9fb0d8")
	Yazi.kutu(_ust, Rect2(pos, Vector2(cw, ch)), Yazi.KOYU, 8.0, kenar, 1.5)
	son_hover_kart_r = Rect2(pos, Vector2(cw, ch))
	son_hover_baslik = ("★ " if yildiz else "") + baslik
	var y := pos.y + 8.0
	if yildiz:
		Yazi.ikon(_ust, "yildiz", Vector2(pos.x + 10 + 5.5, y + Yazi.yuk(px_b) * 0.5), 5.5, Color("f2c14e"), Yazi.KOYU)
	var bw := star_w + Yazi.yaz(_ust, baslik, Vector2(pos.x + 10 + star_w, y), px_b, Color("ffd24a"), Yazi.KOYU, cw - 20.0 - star_w)
	if rozet != "":
		var rc: Color = Modeller.MODEL_RENK.get(rozet, Color("9aa0ad"))
		Yazi.plaka(_ust, rozet.capitalize(), Vector2(pos.x + 10 + bw + 8, y + 1), 11, Yazi.yazi_rengi(rc), rc, Vector2(5, 0), 4.0)
	y += Yazi.yuk(px_b) + 4.0
	if durum != "":
		Yazi.cip(_ust, durum, Vector2(pos.x + 10, y), 12)
		y += Yazi.yuk(12) + 8.0
	for s in satirlar:
		Yazi.yaz(_ust, String(s["m"]), Vector2(pos.x + 10, y), int(s["px"]), s["renk"], Yazi.KOYU, cw - 20.0)
		y += Yazi.yuk(int(s["px"])) + 1.0

var lejant_alt_y := 0.0   ## test: lejant içeriğinin son satırının alt kenarı (kart sınırı r.end.y - 30)
var lejant_metin_r: Array = []   ## test: "Kat plakasında" açıklama bloklarının dikdörtgenleri (kesişmemeli, kart içinde) # dil: yok (yorum)

func _lejant_ciz() -> void:
	var r := Rect2(Vector2(14, 10), Vector2(392, 640))
	lejant_metin_r.clear()
	Yazi.kutu(_ust, r, Yazi.KAGIT, 12.0, Color("2a2433"), 2.0)
	Yazi.yaz(_ust, Dil.t("Overtime: bu bina ne anlatıyor?"), r.position + Vector2(18, 12), 18, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	var x := r.position.x + 18.0
	var y := r.position.y + 42.0
	var bw := r.size.x - 36.0
	var baslik_renk := Color("5a4a6a")
	var aciklama := {
		"working": Dil.t("Oturum ya da işçi çalışıyor."),
		"delegating": Dil.t("Müdür işçileri bekliyor."),
		"waiting": Dil.t("Soru sordu, cevabını bekliyor."),
		"idle": Dil.t("İş bitti, oturum boşta."),
		"stale": Dil.t("İşçi bir süredir yanıt vermedi."),
		"away": Dil.t("Uzun süredir hareket yok."),
	}
	for d in ["waiting", "working", "delegating", "idle", "stale", "away"]:
		Yazi.cip(_ust, d, Vector2(x, y), 12)
		var dl: Array = Yazi.sar(String(aciklama[d]), 12, bw - 142.0, 1)
		for li in dl.size():
			Yazi.yaz(_ust, String(dl[li]), Vector2(x + 142.0, y + float(li) * Yazi.yuk(12) - (Yazi.yuk(12) * 0.5 if dl.size() > 1 else 0.0) + 1.0), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
		y += 25.0
	# v9.5: kat plakasını okumak (simgeler, bekleme yaşı, arka plan, z, bağlam halkası)
	y += 3.0
	Yazi.yaz(_ust, Dil.t("Kat plakasında"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 3.0
	var sol_w := 100.0
	var tx := x + sol_w + 6.0
	var tw := bw - sol_w - 6.0
	# 1) kat simgeleri: altı şekil
	var sk := [Color("c0392b"), Color("2f7fd0"), Color("2f9e6a"), Color("8a5a2b"), Color("c27a10"), Color("b0408a")]
	for i in 6:
		PlazaP.logo_ciz(_ust, [0, 1, 2, 3, 4, 5][i], Vector2(x + 8.0 + i * 16.0, y + 10.0), 5.0, sk[i])
	y += _lejant_satir(tx, y, tw, Dil.t("Kat simgesi + renk = şirket."))
	# 2) bekleme yaşı
	var br := Rect2(Vector2(x, y + 2.0), Vector2(_lejant_rozet_w(Dil.t("14 dk")), Yazi.yuk(11) + 4.0))
	Yazi.kutu(_ust, br, Bekleme.KEHRIBAR_KOYU, 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	Yazi.ikon(_ust, "kum", br.position + Vector2(12.0, br.size.y * 0.5), 4.4, Yazi.yazi_rengi(Bekleme.KEHRIBAR_KOYU), Bekleme.KEHRIBAR_KOYU)
	Yazi.yaz(_ust, Dil.t("14 dk"), br.position + Vector2(21.0, 2.0), 11, Yazi.yazi_rengi(Bekleme.KEHRIBAR_KOYU), Bekleme.KEHRIBAR_KOYU)
	y += _lejant_satir(tx, y, tw, Dil.t("Kum saati = seni bu kadar süredir bekliyor (2 · 14 dk = 2 oturum, en eskisi)."))
	# 3) arka plan
	var ar := Rect2(Vector2(x, y + 2.0), Vector2(_lejant_rozet_w(Dil.t("arka plan")), Yazi.yuk(11) + 4.0))
	var ab := Color("9fb0d0")
	Yazi.kutu(_ust, ar, ab, 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	_plaza._cark_ciz(_ust, ar.position + Vector2(12.0, ar.size.y * 0.5), 5.0, Yazi.yazi_rengi(ab))
	Yazi.yaz(_ust, Dil.t("arka plan"), ar.position + Vector2(21.0, 2.0), 11, Yazi.yazi_rengi(ab), ab)
	y += _lejant_satir(tx, y, tw, Dil.t("arka plan = komut arka planda çalışıyor."))
	# 4) z
	var zr := Rect2(Vector2(x + 2.0, y + 1.0), Vector2(18, 18))
	Yazi.kutu(_ust, zr, Yazi.KOYU, 5.0, Color(1, 1, 1, 0.5), 1.0)
	Yazi.ikon(_ust, "z", zr.get_center(), 3.8, Color("cfe0ff"))
	y += _lejant_satir(tx, y, tw, Dil.t("Z = uzun süredir yanıt yok, takılmış olabilir."))
	# 5) bağlam halkası: üç seviye
	var hk := [{"oran": 0.3, "seviye": "normal"}, {"oran": 0.7, "seviye": "uyari"}, {"oran": 0.95, "seviye": "devir"}]
	for i in 3:
		Bekleme.halka_ciz(_ust, Vector2(x + 10.0 + i * 26.0, y + 10.0), 8.0, hk[i], 3.0)
	y += _lejant_satir(tx, y, tw, Dil.t("halka = bağlam doluluğu. Sarı ≈300k, turuncu ≈400k: yeni oturum öner."))
	# v8: ofis yoğunluğu (bina ve şerit)
	Yazi.yaz(_ust, Dil.t("Ofis yoğunluğu (bina, ofis içi, şerit)"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 3.0
	var seviye_ad := {
		"sakin": [Dil.t("sakin"), Dil.t("pencereler loş, çatıda kuş, herkes kahvede"), Color("cfd8ec")],
		"normal": [Dil.t("normal"), Dil.t("çalışan katların ışığı yanık"), Color("9fe3b5")],
		"yogun": [Dil.t("yoğun"), Dil.t("katlardan tık parçacıkları, masada kupalar"), Color("ffe27a")],
		"haldir": [Dil.t("haldır huldur"), Dil.t("BUSY! neonu, yanıp sönen anten, Pip koşar"), Color("ffa58a")],
	}
	for sv in ["sakin", "normal", "yogun", "haldir"]:
		var sd: Array = seviye_ad[sv]
		var pl := Yazi.plaka(_ust, String(sd[0]), Vector2(x, y), 12, Yazi.MUREKKEP, sd[2], Vector2(7, 1), 8.0)
		Yazi.yaz(_ust, String(sd[1]), Vector2(x + 104, y + 1), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT, r.end.x - x - 104.0 - 12.0)
		y += pl.size.y + 3.0
	y += 3.0
	Yazi.yaz(_ust, Dil.t("Puantaj (Mesai Defteri)"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 1.0
	for l in Yazi.sar(Dil.t("Ekip saatleri (≈): düğme, sağ tık, lobi tabelası, tepsi."), 12, bw, 1):
		Yazi.yaz(_ust, String(l), Vector2(x, y), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
		y += Yazi.yuk(12)
	y += 5.0
	for metin in [Dil.t("Kişiye tıkla: detay · Kata tıkla: ofis · Esc: geri · Sağ tık: menü · Sürükle: taşı · Modlar: binanın üstüne gel.")]:
		for l in Yazi.sar(String(metin), 12, bw, 3):
			Yazi.yaz(_ust, String(l), Vector2(x, y), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
			y += Yazi.yuk(12)
		y += 3.0
	lejant_alt_y = y
	Yazi.yaz(_ust, Dil.t("Kapatmak için tıkla"), Vector2(x, r.end.y - 26), 12, baslik_renk, Yazi.KAGIT)

func _lejant_rozet_w(metin: String) -> float:
	return 6.0 + 12.0 + 3.0 + Yazi.olc(metin, 11) + 6.0

## Lejant satırı açıklaması: rozetle üstten hizalı; satır yüksekliği sarılmış satır sayısına göre (en az 33 px). Dönüş: satır yüksekliği.
func _lejant_satir(tx: float, y: float, tw: float, metin: String) -> float:
	var sl: Array = Yazi.sar(metin, 12, tw, 3)
	for li in sl.size():
		Yazi.yaz(_ust, String(sl[li]), Vector2(tx, y + 3.0 + float(li) * Yazi.yuk(12)), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	lejant_metin_r.append(Rect2(tx, y + 3.0, tw, float(sl.size()) * Yazi.yuk(12)))
	return maxf(33.0, float(sl.size()) * Yazi.yuk(12) + 8.0)

# ---------------------------------------------------------------- v8 B3: yoğunluk görselleri, konfeti
## Gösterilen yoğunluk seviyesi: test/önizleme zorlaması (OFIS_YOGUNLUK) yoksa Yogunluk.seviye_plaza().
func yogunluk_seviye() -> String:
	if zorla_seviye in Yogunluk.SEVIYELER:
		return zorla_seviye
	return yogunluk.seviye_plaza() if yogunluk != null else "normal"

func yogunluk_gece() -> bool:
	return zorla_gece or (yogunluk != null and yogunluk.gece())

func yogunluk_eszaman() -> int:
	if zorla_eszaman >= 0:
		return zorla_eszaman
	return yogunluk.eszaman() if yogunluk != null else 0

## Test / önizleme: seviyeyi ve geceyi zorla (sev boşsa gerçek yoğunluk geri gelir).
func yogunluk_zorla(sev: String, gece := false, esz := -1) -> void:
	zorla_seviye = sev
	zorla_gece = gece
	zorla_eszaman = esz
	yogunluk_uygula()

## v9.2 test/önizleme: tüm şirketlere bu maket temasını zorlar ("" = normal seçim). OFIS_TEMA ortam değişkeni aynısını başlangıçta yapar.
func maket_zorla(tema: String) -> void:
	if _ofis != null:
		_ofis.maket_zorla(tema)

## Sahnelere ve şeride güncel seviyeyi iletir (değişmediyse sahneler bir şey yapmaz; her veri turunda çağrılır).
func yogunluk_uygula() -> void:
	var sev := yogunluk_seviye()
	var gece := yogunluk_gece()
	var esz := yogunluk_eszaman()
	if _plaza != null:
		_plaza.yogunluk_ver(sev, gece, String(_ayin_calisani().get("ad", "")), esz)
	if _ofis != null:
		_ofis.yogunluk_ver(sev, gece)
	if _serit != null:
		_serit.yogunluk_ver(sev, esz, _ekip_bugun())
		_serit.token_ver(_serit_token_metni())

## Bugünkü ekip süresi (sn); Puantaj yok / hazır değil / 0 ise -1. 20 sn önbellek.
func _ekip_bugun() -> float:
	if puantaj == null or not puantaj.hazir_mi:
		return -1.0
	var t := Time.get_ticks_msec() / 1000.0
	if t - _ekip_onb_t > 20.0:
		_ekip_onb_t = t
		var e := float(puantaj.bugun()["ekip_sn"])
		_ekip_onb = e if e > 0.0 else -1.0
	return _ekip_onb

## Ayın çalışanı (lobi plakası); 60 sn önbellek.
func _ayin_calisani() -> Dictionary:
	if puantaj == null or not puantaj.hazir_mi:
		return {}
	var t := Time.get_ticks_msec() / 1000.0
	if t - _ayin_onb_t > 60.0:
		_ayin_onb_t = t
		_ayin_onb = puantaj.ayin_calisani()
	return _ayin_onb

## gun_sonu / rekor olayları: mevcut bildirim kartı ve şerit yoluyla (ayar türlerine uyar: gun_sonu açık, rekor kapalı). Konfeti ayardan bağımsız.
func _v8_olay(e: Dictionary) -> void:
	var tur := String(e.get("tur", ""))
	v8_gecmis.append(e)
	while v8_gecmis.size() > 20:
		v8_gecmis.pop_front()
	if tur == "rekor":
		konfeti_baslat()
	if not bool(bildir.get(tur, false)):
		return
	_olay_dagit(e)

## v8b: bir olayı dağıt. Türü ayarda açıksa görsel kayıt (OlayGorsel) yapılır; plaza ekrandayken köşe kartı ÇIKMAZ (balon + rozet onun yerini alır),
## ses aynen çalar. Plaza küçültülmüş / ekran dışı / başka modda ise kart eskisi gibi çıkar. İşçi bitti / takıldı eski kart yolunda kalır.
func _olay_dagit(e: Dictionary) -> void:
	var tur := String(e.get("tur", ""))
	var gorsel := bool(bildir.get(tur, false)) and olay_gorsel.ekle(e)
	if gorsel:
		if _plaza != null:
			_plaza.olay_basla()
		if _ofis != null and String(e.get("mid", "")) != "":
			_ofis.olay_anim(String(e["mid"]), tur)
	if _bildirim != null:
		if gorsel and plaza_ekranda():
			_bildirim.sadece_ses(e)
		else:
			_bildirim.olay(e)
	if _serit != null:
		_serit.olay(e)

## v10.1: Stüdyo Direktörü giriş anı. Tetik: direktör (Fable müdür) veride ilk kez görününce ya da idle/away -> working/delegating;
## AÇILIŞTAKİ İLK VERİDE YOK (yalnız taban); aynı oturum için 30 dk'da bir. Süs: ses yok, bildirim kartı yok, _one_getir yok, odak/bayrak değişikliği yok.
func _direktor_izle(d: Dictionary) -> void:
	var ilk := not _dir_baz
	_dir_baz = true
	var yeni := {}
	var simdi := Time.get_ticks_msec()
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			if not bool(m.get("direktor", false)):
				continue
			var mid := String(m.get("id", ""))
			var st := String(m.get("state", ""))
			yeni[mid] = st
			if ilk:
				continue
			var calisiyor := st in ["working", "delegating"]
			var once = _dir_durum.get(mid, null)
			var gir := false
			if once == null:
				gir = st != "away"   # veride ilk kez göründü
			elif calisiyor and String(once) in ["idle", "away"]:
				gir = true
			if gir and simdi - int(_dir_son_ms.get(mid, -DIR_ARALIK_MS * 2)) >= DIR_ARALIK_MS:
				_direktor_giris(mid, String(m.get("ad", "")))
	_dir_durum = yeni

## Giriş anını göster (zorla: 30 dk sınırı yok sayılır; test ve elle).
func direktor_giris_zorla(mid: String) -> void:
	var m := _mudur_bul(mid)
	_direktor_giris(mid, String(m.get("ad", "")))

func _direktor_giris(mid: String, ad: String) -> void:
	direktor_giris_say += 1
	_dir_son_ms[mid] = Time.get_ticks_msec()
	if _plaza != null and _plaza.has_method("direktor_giris_basla"):
		_plaza.direktor_giris_basla(mid, ad)
	# ofis görünümünde o kat açıksa: direktör masasına yürür (sahne_ofis.direktor_giris; yoksa sessizce atlanır)
	if _ofis != null and _arka(gorunum) == "ofis" and _ofis.has_method("direktor_giris") and _kat_key_of(mid, "") == _kat_key:
		_ofis.direktor_giris(mid)

## Müdür direktör mü (bildirim kartı başlığındaki ★ için).
func direktor_mi(mid: String) -> bool:
	return bool(_mudur_bul(mid).get("direktor", false))

## Plaza şu an kullanıcının ekranında görünüyor mu (kart yerine balon).
func plaza_ekranda() -> bool:
	if mod != "plaza" or _plaza == null or gorunum != "plaza":   # ofis / detay / pano görünümünde plaza katmanı görünmez: kart eskisi gibi
		return false
	if test:
		return test_plaza_ekranda
	if DisplayServer.get_name() == "headless":
		return false
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED or not _plaza_gorunur():
		return false
	var pr := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	for i in DisplayServer.get_screen_count():
		if DisplayServer.screen_get_usable_rect(i).intersects(pr):
			return true
	return false

## Rekor anı: plazada (ana pencere üstünde) ya da şeritte 2 sn konfeti; ses yok, bildirim modunda gösterilmez.
func konfeti_baslat() -> void:
	konfeti_say += 1
	if mod == "serit" and _serit != null:
		_serit.konfeti_baslat()
		return
	if mod != "plaza" or _ust == null:
		return
	_konfeti_bas = maxi(1, Time.get_ticks_msec())
	if _konfeti_tm == null:
		_konfeti_tm = Timer.new()
		_konfeti_tm.wait_time = 0.2   # ≤ 5 fps
		_konfeti_tm.timeout.connect(_konfeti_tik)
		add_child(_konfeti_tm)
	_konfeti_tm.start()
	_ust.queue_redraw()

func konfeti_aktif() -> bool:
	return _konfeti_bas > 0 and Time.get_ticks_msec() - _konfeti_bas < 2000

func _konfeti_tik() -> void:
	if _ust != null:
		_ust.queue_redraw()
	if not konfeti_aktif():
		_konfeti_bas = 0
		_konfeti_tm.stop()

func _konfeti_ciz() -> void:
	var t := float(Time.get_ticks_msec() - _konfeti_bas) / 1000.0
	for i in 70:
		var x0 := fposmod(float(i) * 97.3 + 31.0, float(W))
		var hiz := 260.0 + float((i * 37) % 170)
		var y := -12.0 + t * hiz + float((i * 13) % 20)
		if y > H:
			continue
		var dx := sin(t * 3.2 + float(i)) * 9.0
		_ust.draw_rect(Rect2(Vector2(x0 + dx, y), Vector2(5, 8) if i % 2 == 0 else Vector2(8, 5)), Serit.KONFETI_RENK[i % Serit.KONFETI_RENK.size()])

## CSV klasörü: normal modda Belgeler/Overtime; test modunda geçici klasör (gerçek Belgeler'e yazılmaz).
func csv_klasoru() -> String:
	if test:
		return PlatformYol.gecici() + "/overtime_csv_test"
	return (OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS) + "/Overtime").replace("\\", "/")

func csv_yolu(tarih: String) -> String:
	return csv_klasoru() + "/puantaj_%s.csv" % tarih

## v9.6.3: odak kendi küçük kutumuza (cevap / kat adı / isim) geçtiyse ana pencere bayrak DEĞİŞTİRMEZ. Değiştirirse Godot plazayı
## HWND_TOPMOST ile yeniden en üste koyar ve kutu plazanın arkasında kalır (kullanıcı hatası 2026-11-26). Godot `transient` Windows'ta sahip kurmuyor.
## Uygulamanın tamamı odağı kaybederse (NOTIFICATION_APPLICATION_FOCUS_OUT) v9.6.1 kuralı aynen çalışır.
func _diyalog_acik() -> bool:
	for w in [_cevap_w, _metin_w, _isim_w, _hook_w]:
		if w != null and is_instance_valid(w) and (w as Window).visible:
			return true
	return false

# ---------------------------------------------------------------- v10.4 E6: hook köprüsü (isteğe bağlı; ayrıntı VERI_SOZLESMESI.md)
var _hook: HookKopru = null
var _hook_acik := false                 ## önbellek: ayar dosyası yalnız açılışta ve açma/kapama anında okunur (kapalıyken 1 sn'lik yoklama yok)
var _hook_t := 0.0
var _hook_w: ConfirmationDialog = null
var hook_olay_say := 0                   ## test: köprüden kart olarak dağıtılan olay sayısı
var son_hook_olay: Dictionary = {}       ## test
var hook_son_hata := ""                  ## test: son hata metni (AcceptDialog'da gösterilen)

func _hook_durum_oku() -> bool:
	if test and OS.get_environment("OFIS_HOOK_ACIK") == "1":
		return true   # test kancası (yalnız OFIS_TEST'te): köprü açık sayılır, settings.json'a dokunulmaz
	return HookKopru.acik_mi()

func hook_acik_mi() -> bool:
	return _hook_acik

func _hook_yokla() -> void:
	if _hook == null:
		return
	for h in _hook.oku(Time.get_unix_time_from_system()):
		_hook_olay(h)

## Köprüden gelen olay: mevcut bildirim kartı yolu (tür "izin"). Müdür okuyucu verisinden id == sid ile bulunur; yoksa kat "" ve ad = cwd son klasörü.
func _hook_olay(h: Dictionary) -> Dictionary:
	var sid := String(h.get("sid", ""))
	var kat := ""
	var ad := ""
	var baslik := ""
	var bulundu := false
	if sid != "":
		for f in _veri.get("floors", []):
			for m in f.get("managers", []):
				if String(m.get("id", "")) == sid and not bulundu:
					bulundu = true
					kat = String(f.get("name", ""))
					ad = String(m.get("ad", ""))
					baslik = String(m.get("title", ""))
	if not bulundu:
		ad = String(h.get("cwd", "")).replace("\\", "/").trim_suffix("/").get_file()
	var arac := String(h.get("arac", ""))
	var metin := (Dil.t("İzin istiyor: %s") % arac) if arac != "" else Dil.t("İzin istiyor")
	var ozet := String(h.get("ozet", ""))
	if ozet != "":
		metin += " · " + ozet
	var now := Time.get_unix_time_from_system()
	var e := {"tur": "izin", "ad": ad, "kat": kat, "baslik": baslik, "mid": sid, "durum": "waiting", "guncel_is": "", "soru": "", "secenekler": [],
		"recap": "", "zaman": now, "simdi": now, "metin": metin, "arac_ad": arac}
	hook_olay_say += 1
	son_hook_olay = e
	if bool(bildir.get("izin", true)):
		_olay_dagit(e)
	return e

## Tepsi: "Hook köprüsü: izin istemi kartı". YALNIZ kullanıcı tıklamasıyla; önce ne yazılacağı gösterilir, onayla uygulanır.
func hook_kopru_tikla() -> void:
	if not HookKopru.desteklenir() and not test:
		return
	if _hook_w != null and is_instance_valid(_hook_w):
		return
	var kapatiyor := HookKopru.acik_mi()   # gerçek durum ayar dosyasından
	var on := HookKopru.onizle_kapat() if kapatiyor else HookKopru.onizle_ac()
	if String(on.get("hata", "")) != "":
		hook_hata_goster(String(on["hata"]))
		return
	var gov := VBoxContainer.new()
	gov.custom_minimum_size = Vector2(600, 400)
	gov.add_theme_constant_override("separation", 8)
	var ust := Label.new()
	ust.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ust.custom_minimum_size = Vector2(600, 0)
	var yol := String(on["yol"])
	if kapatiyor:
		ust.text = Dil.t("Dosya: %s\nKaldırılacak girdiler (yalnız Overtime'ın işaretli hook'ları):") % yol
	else:
		ust.text = Dil.t("Dosya: %s\nEklenecek girdiler (var olan içerik korunur; yedek alınır):") % yol
	gov.add_child(ust)
	var te := TextEdit.new()
	te.text = String(on["eklenecek_metin"])
	te.editable = false
	te.size_flags_vertical = Control.SIZE_EXPAND_FILL
	te.custom_minimum_size = Vector2(600, 240)
	te.add_theme_font_size_override("font_size", 12)
	gov.add_child(te)
	var alt := Label.new()
	alt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alt.custom_minimum_size = Vector2(600, 0)
	if kapatiyor:
		alt.text = Dil.t("Dosya sizden sonra değişmediği için yedekten bayt bayt geri yüklenecek.") if bool(on.get("geri_yukle", false)) else Dil.t("Dosyayı siz de değiştirdiğiniz için yalnız Overtime'ın girdileri çıkarılacak; diğer içeriğe dokunulmaz.")
	else:
		alt.text = Dil.t("Claude Code yeni oturumlarda ya da dosya izleyicisiyle algılar.") + "\n" + Dil.t("Hook'lar yalnız gözlemcidir: izin kararına karışmaz, hiçbir şey yazdırmaz.")
	gov.add_child(alt)
	var dlg := ConfirmationDialog.new()
	dlg.title = Dil.t("Overtime · Hook köprüsü")
	dlg.dialog_text = ""
	dlg.ok_button_text = Dil.t("Kaldır") if kapatiyor else Dil.t("Ekle")
	dlg.cancel_button_text = Dil.t("Vazgeç")
	dlg.exclusive = false
	dlg.add_child(gov)
	dlg.confirmed.connect(func(): hook_onayla(kapatiyor))
	dlg.canceled.connect(hook_diyalog_kapat)
	dlg.close_requested.connect(hook_diyalog_kapat)
	get_tree().root.add_child(dlg)
	_hook_w = dlg
	odak_al()
	dlg.popup_centered(Vector2i(640, 470))
	if test:
		dlg.position += test_ofset()

func hook_diyalog_kapat() -> void:
	if _hook_w != null and is_instance_valid(_hook_w):
		_hook_w.queue_free()
	_hook_w = null

## "Ekle" / "Kaldır" onayı. Hata -> AcceptDialog, dosyaya dokunulmaz.
func hook_onayla(kapat: bool) -> void:
	hook_diyalog_kapat()
	var h := HookKopru.kapat() if kapat else HookKopru.ac()
	if h != "":
		hook_hata_goster(h)
		return
	_hook_acik = not kapat
	_hook_t = 0.0

func hook_hata_goster(metin: String) -> void:
	hook_son_hata = metin
	var ad := AcceptDialog.new()
	ad.title = Dil.t("Overtime · Hook köprüsü")
	ad.dialog_text = metin
	ad.ok_button_text = Dil.t("Tamam")
	ad.exclusive = false
	ad.confirmed.connect(ad.queue_free)
	ad.canceled.connect(ad.queue_free)
	get_tree().root.add_child(ad)
	ad.popup_centered(Vector2i(480, 160))
	if test:
		ad.position += test_ofset()
