extends Control
## Uygulama katmanı 1/6 (taban): sabitler, durum değişkenlerinin çoğu, ayar/pencere, veri yardımcıları, yoğunluk/konfeti/olay dağıtımı.
## Zincir: uyg_taban -> uyg_cizim -> uyg_gezinme -> uyg_diyalog -> uyg_menu -> uygulama.gd (sahnedeki betik). Üst katman alttakini çağırabilir, tersi olmaz.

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
var masaustu_widget := false            ## macOS: masaüstü simge düzeyinde (kCGDesktopIconWindowLevel) sabit pencere   # dil: yok (yorum)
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
var _okuyucu: CokluOkuyucu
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
var _poli_son_ms := 0
var _detay_kaynak := "ofis"
var _kz: Kaydirici = null              ## basılı kaydırma (çubuk / içerik sürükleme)
var _tik_bekle := false                ## kaydırılabilir bölgede basış: sürüklenmezse bırakınca tıklama sayılır
var _tik_nokta := Vector2.ZERO
var _geri_yol: GeriYol
var gorev_cubugunda_gizle := true         ## v8b: görev çubuğu + alt-tab'tan gizle (Windows: gorev_gizle.exe, macOS: MacPencere.dock_gizle) # dil: yok (yorum)
var gozcu_pid := -1                       ## gözcü sürecin PID'i (yalnız kendi başlattığım)
var gozcu_yolu := ""
var _kucultuldu := false                  ## macOS: çerçevesiz pencere MODE_MINIMIZED desteklemediğinden küçültme durumu
var _mac_pencere: Object = null
var _ada_tm: Timer = null
var olay_gorsel := OlayGorsel.new()       ## v8b: olay anı (plaza yanıp sönme + balon + rozet, şerit rozet + sayaç) durumu
var test_plaza_ekranda := false           ## test: plaza "ekranda" sayılsın (varsayılan: testte eski kart davranışı; v8b testi açar)
var test_hatirlatma := false             ## v10.7 test: hatırlatma testte yalnız açıkça istenince (başka bölümlerin sayaçları bozulmasın)
const HATIRLATMA_SN := [120.0, 300.0]   ## v10.7: hâlâ bekleyen müdür için tekrar (ses + kart/balon + şerit flaşı): 2 dk ve 5 dk
var _hatir := {}                        ## mid -> {t0: ms, n: verilen hatırlatma, e: ilk olay}
var hatirlatma_say := 0                 ## test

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
## Plaza penceresi gerçekten görünür boyutta mı (headless: her zaman evet).
func _plaza_gorunur() -> bool:
	return DisplayServer.get_name() == "headless" or (not _kucultuldu and DisplayServer.window_get_size().x >= 64)

func _mac_mi() -> bool:
	return OS.get_name() == "macOS"

func _mac_pencere_nesnesi() -> Object:
	if DisplayServer.get_name() == "headless" or test or not PlatformYol.mac():
		return null
	if _mac_pencere == null and ClassDB.class_exists("MacPencere"):
		_mac_pencere = ClassDB.instantiate("MacPencere")
	return _mac_pencere

func _mac_pencere_temizle() -> void:
	var mp := _mac_pencere_nesnesi()
	if mp != null:
		mp.call("pencere_temizle", true)
		_masaustu_pencere_uygula()

func _mac_pencere_gizle(gizle: bool) -> void:
	var mp := _mac_pencere_nesnesi()
	if mp != null:
		mp.call("pencere_gizle", gizle)

func _masaustu_pencere_uygula() -> void:
	var mp := _mac_pencere_nesnesi()
	if mp != null:
		mp.call("masaustu_modu", masaustu_widget and mod == "plaza" and _ust_uygula_mi())

func _mac_erisim_var_mi() -> bool:
	var mp := _mac_pencere_nesnesi()
	return mp != null and bool(mp.call("erisim_var_mi"))

## v10.1: Stüdyo Direktörü giriş anı (SES YOK, kart YOK, öne getirme YOK, odak/bayrak değişikliği YOK)
var direktor_giris_say := 0
var _dir_durum := {}            ## mid -> son görülen state (ilk taramada yalnız taban kurulur)
var _dir_baz := false
var _dir_son_ms := {}           ## mid -> son giriş anı (msec); aynı oturum için 30 dk
const DIR_ARALIK_MS := 30 * 60 * 1000
## v10.3: şerit token satırı varsayılanı = res://ayarlar.json "serit_token" (yoksa false).
func _serit_token_varsayilan() -> bool:
	var y := "res://ayarlar.json"
	if FileAccess.file_exists(y):
		var d = JSON.parse_string(FileAccess.get_file_as_string(y))
		if d is Dictionary:
			return bool(d.get("serit_token", false))
	return false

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

func _ust_uygula_mi() -> bool:
	return not test or test_ust_zorla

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
		masaustu_widget = bool(d.get("masaustu_widget", false)) and PlatformYol.mac()
		if masaustu_widget:
			hep_ustte = false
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
	if mod == "plaza" and not _kucultuldu and _plaza_gorunur() and DisplayServer.get_name() != "headless":
		_kayit_konum = DisplayServer.window_get_position()
		_konum_var = true
	var mevcut := {}
	if FileAccess.file_exists(_ayar_yol):
		var eski = JSON.parse_string(FileAccess.get_file_as_string(_ayar_yol))
		if eski is Dictionary:
			mevcut = eski   # kat_adlari gibi başka anahtarları koru
	mevcut.merge({"x": _kayit_konum.x, "y": _kayit_konum.y, "olcek": olcek, "ust": hep_ustte, "masaustu_widget": masaustu_widget, "lejant": lejant_goruldu, "hosgeldin_goruldu": hosgeldin_goruldu,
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
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, hep_ustte and not masaustu_widget and _ust_uygula_mi())
	_masaustu_pencere_uygula.call_deferred()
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
	var simdi := Time.get_ticks_msec()
	_poli_say = 8 if (simdi - _poli_son_ms < 160) else 3
	_poli_istek = true

func _poligon_hesapla() -> void:
	if _gecis or (_plaza != null and _plaza.acik_anim_surer()):
		_poli_say = 2
		return
	_poli_istek = false
	_poli_son_ms = Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless" or mod != "plaza":
		return
	var img := get_viewport().get_texture().get_image()
	_poli = Poligon.hull(img, 4, 0.06)
	if DisplayServer.get_name() != "headless" and _poli.size() >= 3:
		DisplayServer.window_set_mouse_passthrough(_poli)

# ---------------------------------------------------------------- veri
var _tarama_gorev := -1
var _tarama_sonuc: Dictionary = {}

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


func _esleme_anahtari(mid: String) -> String:
	var m := _mudur_bul(mid)
	if not m.is_empty() and String(m.get("esleme_anahtari", "")) != "":
		return String(m["esleme_anahtari"])
	return mid.substr(0, 8)


## Oturumun kendi katının anahtarı (tıklama hedefi kat anahtarıyla çözülür; yoksa yedek).
func _kat_key_of(mid: String, yedek := "") -> String:
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return String(f.get("key", ""))
	return yedek

## Yeni veriye kalıcı çalışan adlarını yazar, "Boşver" kayıtlarını uygular (waiting -> idle; yeniden etkinleşen kayıt düşer).
func _veriyi_isle(d: Dictionary) -> void:
	# Örnek veri/eski sözleşme uyumluluğu: sağlayıcı ve hedef alanları yoksa Claude kabul et.
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("provider", "")) == "":
				m["provider"] = "claude"
			if String(m.get("esleme_anahtari", "")) == "":
				var mid := String(m.get("id", ""))
				m["esleme_anahtari"] = mid.substr(0, 8) if String(m.get("provider", "claude")) == "claude" else mid
			if not (m.get("hedef") is Dictionary):
				var lid := String(m.get("local_id", ""))
				var rx := RegEx.new()
				rx.compile("^local_[A-Za-z0-9_-]+$")
				var url := ("claude://code/continue?session=" + lid) if rx.search(lid) != null else ""
				m["hedef"] = {"acilabilir": url != "", "cevap_verilebilir": url != "", "strateji": "claude_desktop" if url != "" else "none", "url": url, "otomatik_yapistir": true}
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

# ---------------------------------------------------------------- v9.4: Claude'a cevap (pano + oturumu aç + yapıştır; ENTER ASLA GÖNDERİLMEZ)
var oyun_profili_acik := true          ## v10a ayar: tam ekranda kendiliğinden yalnız bildirim (oyun_profili.gd)
var serit_token := false               ## v10.3 ayar (kullanıcı): şeritte "Bugün ≈X token · yönetici %Y" satırı; varsayılan ayarlar.json (false)   # dil: yok
var _stok_t := -100.0                  ## şerit token satırı önbelleği (20 sn)
var _stok_metin := ""
var oyun_profili: OyunProfili = null
var otomatik_yapistir := true            ## ayar dosyası: otomatik_yapistir (yapistir.exe Ctrl+V yollar; Enter asla)
var _cevap_w: Window = null
# ---------------------------------------------------------------- gezinme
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
	if tur == "bekliyor" and String(e.get("mid", "")) != "" and not bool(e.get("hatirlatma", false)):
		_hatir[String(e["mid"])] = {"t0": OlayGorsel.simdi_ms(), "n": 0, "e": e.duplicate()}
	var gorsel := bool(bildir.get(tur, false)) and olay_gorsel.ekle(e)
	if gorsel:
		if _plaza != null:
			_plaza.olay_basla()
		if _ofis != null and String(e.get("mid", "")) != "":
			_ofis.olay_anim(String(e["mid"]), tur)
	var ada_karsilar := PlatformYol.mac() and not test and _ada_gosterilebilir()
	if _bildirim != null:
		if (gorsel and plaza_ekranda()) or ada_karsilar:
			_bildirim.sadece_ses(e)
		else:
			_bildirim.olay(e)
	_ada_olay(e)
	if _serit != null:
		_serit.olay(e)

# ---------------------------------------------------------------- macOS dinamik ada (bildirim/küçültme)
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
	var metin := Dil.t("Küçültüldü") if _kucultuldu else Dil.t("Bildirim modu")
	var bekl := bekleyen > 0
	if bekleyen > 0:
		metin = Dil.t("%d bekliyor") % bekleyen
	elif calisan > 0:
		metin = Dil.t("%d çalışıyor") % calisan
	return {"metin": metin, "ac_metin": Dil.t("Plazayı aç"), "bekliyor": bekl}

var _ada_hizli_aktif := false
var _ada_hizli_gen := 0
var _ada_kuyruk: Array = []
var _ada_uyari_aktif := false
var _ada_uyari_mid := ""
var _ada_uyari_anahtar := ""

func _ada_hizli_ac(sure: float) -> void:
	if not is_inside_tree():
		return
	if not _ada_hizli_aktif:
		_ada_hizli_aktif = true
		call("hizli", true)
	_ada_hizli_gen += 1
	var gen := _ada_hizli_gen
	get_tree().create_timer(sure).timeout.connect(func() -> void:
		if gen == _ada_hizli_gen and _ada_hizli_aktif:
			_ada_hizli_aktif = false
			call("hizli", false)
	)

func _ada_gosterilebilir() -> bool:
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
	if not PlatformYol.mac() or DisplayServer.get_name() == "headless" or test:
		if not _ada_gosterilebilir():
			_ada_uyari_temizle()
		return
	var mp := _mac_pencere_nesnesi()
	if mp == null:
		return
	if _ada_gosterilebilir():
		if animasyon:
			_ada_hizli_ac(1.75)
		var oz := _ada_ozet()
		mp.call("ada_goster", String(oz["metin"]), String(oz["ac_metin"]), bool(oz["bekliyor"]), animasyon)
		if _ada_tm != null and _ada_tm.is_stopped():
			_ada_tm.start()
	else:
		_ada_uyari_temizle()
		mp.call("ada_gizle")
		if _ada_tm != null and not _ada_tm.is_stopped():
			_ada_tm.stop()

func _ada_yokla() -> void:
	if not PlatformYol.mac() or DisplayServer.get_name() == "headless" or test:
		return
	var mp := _mac_pencere_nesnesi()
	if mp == null:
		return
	if bool(mp.call("ada_tiklandi_mi")):
		var hedef_mid := _ada_uyari_mid if _ada_uyari_aktif else ""
		_ada_uyari_temizle()
		call_deferred("plazaya_don")
		if hedef_mid != "" and not _mudur_bul(hedef_mid).is_empty():
			call_deferred("detay_ac", hedef_mid)
		return
	if _ada_uyari_aktif and bool(mp.call("ada_uyari_bitti_mi")):
		_ada_sonraki_uyari()

## v10.7: bekleyen müdür hâlâ bekliyorsa (OlayGorsel kaydı duruyorsa) HATIRLATMA_SN anlarında olay bir kez daha dağıtılır:
## ses + (plaza ekrandaysa balon, değilse köşe kartı) + şerit flaşı + ofiste el sallama. Odak/bayrak değişikliği yok (_olay_dagit yolu). Veri turunda çağrılır.
func _hatirlatma_kontrol() -> void:
	if _hatir.is_empty() or (test and not test_hatirlatma):
		return
	var simdi := OlayGorsel.simdi_ms()
	for mid in _hatir.keys():
		var k: Dictionary = olay_gorsel.kayit_of(mid)
		if k.is_empty() or String(k.get("tur", "")) != "bekliyor":
			_hatir.erase(mid)
			continue
		var h: Dictionary = _hatir[mid]
		var n: int = h["n"]
		if n >= HATIRLATMA_SN.size() or float(simdi - int(h["t0"])) / 1000.0 < float(HATIRLATMA_SN[n]):
			continue
		h["n"] = n + 1
		var e2: Dictionary = (h["e"] as Dictionary).duplicate()
		e2["hatirlatma"] = true
		if e2.has("simdi"):   # kart yaşı ("az önce" değil, geçen süre) ilk olaydan bu yana ilerlesin
			e2["simdi"] = float(e2["simdi"]) + float(simdi - int(h["t0"])) / 1000.0
		hatirlatma_say += 1
		_olay_dagit(e2)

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
var _hook_w: ConfirmationDialog = null
