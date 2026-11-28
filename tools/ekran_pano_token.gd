extends SceneTree
## v10.3 "Kota" arayüz: Mesai Defteri Token sekmesi, Ekip ağacında token payı + tur rozeti, detayda rozet, Günün brifingi kartı, şerit token satırı.
## Gizli masaüstü: powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_pano_token.gd   (TR)
##                 $env:OFIS_DIL='en'; powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_pano_token.gd   (EN)
## Beklentiler fikstürden (tests/fixtures/ornek_model*.json + ornek_token.json -> Puantaj.ornek_token_gun) API ile türetilir; sabit sayı yok. Görüntüler: shots/v103a_*.png
const FIKSTUR_KOK := "user://puantaj_v103a_test/kok"
const TEST_VERI := "user://puantaj_v103a_test/veri"
const TEST_AYAR := "user://puantaj_v103a_test/yok_ayar.json"
const ON_EK := "v103a_"

var app: Control
var pz: Puantaj
var sonuc: Array = []
var _guncel: Dictionary
var _kayit: Array = []
var en := false
var min_px := 99
var min_kontrast := 99.0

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

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s%s.png" % [ON_EK, "en_" if en else "", ad])

func _kaydet(ad: String) -> void:
	await _kare(3)
	root.get_viewport().get_texture().get_image().save_png(_yol(ad))
	print("kaydedildi: ", ad)

func _kaydet_serit(ad: String) -> void:
	await _kare(3)
	app._serit.pencere.get_texture().get_image().save_png(_yol(ad))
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

func _yazi(t: String, px := -1) -> Dictionary:
	for k in _kayit:
		if String(k.get("m", "")) == t and (px < 0 or int(k.get("px", 0)) == px):
			return k
	return {}

## Yazı tam metniyle çizildi (kısaltma olmadı), px >= 11, kontrast >= 4,5; en küçük değerleri tutar.
func _yeni_yazi(ad: String, t: String, px := -1) -> bool:
	var k := _yazi(t, px)
	if k.is_empty():
		_kontrol("%s: '%s' tam çizildi" % [ad, t], false)
		return false
	var kn := Yazi.oran(k["fg"], k["bg"])
	min_px = mini(min_px, int(k["px"]))
	min_kontrast = minf(min_kontrast, kn)
	_kontrol("%s: '%s' px %d >= 11, kontrast %.2f >= 4,5" % [ad, t, int(k["px"]), kn], int(k["px"]) >= 11 and kn >= 4.5)
	return true

func _icerir(parca: String) -> bool:
	for k in _kayit:
		if String(k.get("m", "")).find(parca) >= 0:
			return true
	return false

func _tikla(p: Vector2) -> void:
	app.fare_hareket(p)
	app.fare_tikla(p, MOUSE_BUTTON_LEFT)
	await _gecis_bekle()

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d.duplicate(true))

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

func _kat_bul(d: Dictionary, key: String) -> Dictionary:
	for f in d["floors"]:
		if String(f["key"]) == key:
			return f
	return {}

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
	# --- örnek Puantaj: boş kök + 7 günlük sentetik token (Puantaj.ornek_token_gun), yalnız bellek ve test dizini
	_sil("user://puantaj_v103a_test")
	DirAccess.make_dir_recursive_absolute(FIKSTUR_KOK)
	DirAccess.make_dir_recursive_absolute(TEST_VERI)
	pz = Puantaj.new(FIKSTUR_KOK, TEST_VERI, TEST_AYAR)
	pz.tz_sn = 0.0
	pz.esik_sn = 600.0
	pz.simdi_sn = float(_guncel["now"])
	pz.tara_senkron()
	var bugun := pz.bugun_anahtar()
	for i in 7:
		var tarih := pz.tarih_ekle(bugun, i - 6)
		var g := pz._gun_iskelet(tarih)
		g["ekip_sn"] = 3600 * (4 + i)
		g["sen_sn"] = 3600
		g["token"] = Puantaj.ornek_token_gun(i, "en" if en else "tr")
		pz._kilit.lock()
		pz._gunler[tarih] = g
		pz._kilit.unlock()
	app.puantaj = pz
	app._ekip_onb_t = -100.0
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(_guncel)
	await _bekle(1.5)
	app.yogunluk_zorla("normal", false)
	await _testler()
	var kotu := sonuc.count(false)
	pz.kapat()
	_sil("user://puantaj_v103a_test")
	print("OLCUM: en küçük px=%d, en düşük kontrast=%.2f" % [min_px, min_kontrast])
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	var d := _guncel.duplicate(true)
	Isimler.isle(d)
	var bugun := pz.bugun_anahtar()
	var bu := pz.token_bugun()
	var ha := pz.token_hafta()
	var top := int(bu["toplam"]["token"])
	_kontrol("fikstür: bugün token %d > 0, hafta %d >= bugün" % [top, int(ha["toplam"]["token"])], top > 0 and int(ha["toplam"]["token"]) >= top)
	# direktörlü kat (ilk) + kimlikler
	var dir_kat := {}
	for fl in d["floors"]:
		for m in fl["managers"]:
			if String(m.get("rutbe", "")) == "direktor" and dir_kat.is_empty():
				dir_kat = fl
	_kontrol("veride direktörlü kat var (%s)" % String(dir_kat.get("name", "")), not dir_kat.is_empty())
	var kat_key := String(dir_kat["key"])

	# ============================================================ 1) Mesai Defteri: Token sekmesi
	print("== Token sekmesi")
	app.puantaj_ac()
	await _gecis_bekle()
	_kontrol("pano açıldı", app.gorunum == "puantaj")
	var sk: Rect2 = PuantajPano.SEKME_R[3]
	var hh: Dictionary = app._pano.hedef_at(sk.get_center())
	_kontrol("4. sekme hedef_at: sekme idx 3", String(hh.get("tip", "")) == "sekme" and int(hh.get("idx", -1)) == 3)
	var ayrik := true
	for i in 4:
		for j in range(i + 1, 4):
			ayrik = ayrik and not (PuantajPano.SEKME_R[i] as Rect2).intersects(PuantajPano.SEKME_R[j])
	_kontrol("4 sekme çakışmıyor", ayrik)
	await _tikla(sk.get_center())
	_kontrol("sekmeye tık -> sekme 3", app._pano.sekme == 3)
	app._pano.sekme_ayarla(9)
	_kontrol("sekme_ayarla clamp (9 -> 3)", app._pano.sekme == 3)
	await _topla([app._pano, app._pano._ic])
	_yeni_yazi("sekme adı", PuantajPano.sekme_adi(3), 14)
	_yeni_yazi("bugün token", Bekleme.token_metni(top), 17)
	_yeni_yazi("hafta token", Bekleme.token_metni(int(ha["toplam"]["token"])), 17)
	_yeni_yazi("bugün önbellek", Dil.t("önbellek %s") % Bekleme.token_metni(int(bu["toplam"]["cr"])), 11)
	_yeni_yazi("hafta önbellek", Dil.t("önbellek %s") % Bekleme.token_metni(int(ha["toplam"]["cr"])), 11)
	var yo := float(int(bu["yonetici"]["token"])) / float(top)
	_yeni_yazi("yönetici oranı", Dil.t("Yönetici %s") % PuantajPano.yuzde(yo), 12)
	_yeni_yazi("işçi oranı", Dil.t("İşçi %s") % PuantajPano.yuzde(float(int(bu["isci"]["token"])) / float(top)), 12)
	_kontrol("yönetici + işçi = toplam", int(bu["yonetici"]["token"]) + int(bu["isci"]["token"]) == top)
	var mt := 0
	for mk in bu["model"]:
		mt += int(bu["model"][mk]["token"])
		if int(bu["model"][mk]["token"]) > 0:
			_yeni_yazi("model %s" % mk, PuantajPano.token_pay(int(bu["model"][mk]["token"]), top), 12)
	_kontrol("model toplamı = bugün toplamı", mt == top)
	# en çok 5 oturum
	var sirali: Array = PuantajPano._oturum_sirala(bu["oturum"])
	_kontrol("en çok 5 oturum (%d), azalan" % sirali.size(), sirali.size() == mini(5, (bu["oturum"] as Dictionary).size()) and sirali.size() >= 3)
	var azalan := true
	for i in range(1, sirali.size()):
		azalan = azalan and int(sirali[i - 1][1]) >= int(sirali[i][1])
	_kontrol("oturumlar azalan sırada", azalan)
	for e in sirali:
		_yeni_yazi("oturum %s" % PuantajPano.mudur_adi(app._veri, String(e[0])), PuantajPano.token_pay(int(e[1]), top), 12)
		_yeni_yazi("oturum adı", PuantajPano.mudur_adi(app._veri, String(e[0])), 13)
	# şerit dağılımı + "Direktör: ≈X · %Y"
	var sr := Zincir.token_serit(dir_kat, bu["oturum"])
	var kt := 0
	var elle := 0
	for k in sr:
		kt += int(sr[k]["token"])
	for m in dir_kat["managers"]:
		elle += int(bu["oturum"].get(String(m["id"]), {}).get("token", 0))
	_kontrol("şerit token toplamı = kat müdürleri toplamı (%d)" % kt, kt == elle and kt > 0)
	_kontrol("şeritlerde direktör anahtarı var", sr.has(Zincir.SERIT_DIREKTOR))
	for k in sr:
		_yeni_yazi("şerit %s" % PuantajPano.serit_adi(String(k)), PuantajPano.token_pay(int(sr[k]["token"]), kt), 12)
	_yeni_yazi("direktör bilgi satırı", Dil.t("Direktör: %s") % PuantajPano.token_pay(int(sr[Zincir.SERIT_DIREKTOR]["token"]), kt), 12)
	var dk := _yazi(Dil.t("Direktör: %s") % PuantajPano.token_pay(int(sr[Zincir.SERIT_DIREKTOR]["token"]), kt), 12)
	_kontrol("direktör satırı uyarı rengi değil (soluk mor)", not dk.is_empty() and dk["fg"] == PuantajPano.SOLUK)
	# para birimi yok
	var para := false
	for k in _kayit:
		var mm := String(k["m"])
		if mm.find("$") >= 0 or mm.find("€") >= 0 or mm.find("₺") >= 0 or mm.to_lower().find("usd") >= 0 or mm.to_lower().find("fiyat") >= 0 or mm.to_lower().find("price") >= 0:
			para = true
	_kontrol("Token sekmesinde para/fiyat metni yok", not para)
	app._pano.kay.ofs = 0.0
	await _kaydet("token_ust")
	# alta kaydır -> CSV düğmesi
	for i in 30:
		app._pano.kaydir(1)
	await _topla([app._pano, app._pano._ic])
	await _kaydet("token_alt")
	var csv_h := {}
	for h in app._pano._hedefler:
		if String(h.get("tip", "")) == "csv":
			csv_h = h
	_kontrol("Token sekmesinde CSV düğmesi var", not csv_h.is_empty())
	if not csv_h.is_empty():
		await _tikla((csv_h["r"] as Rect2).get_center())
		_kontrol("CSV düğmesi çalıştı (%s)" % app._pano.csv_mesaj, app._pano.csv_yol != "" and FileAccess.file_exists(app._pano.csv_yol))
		if app._pano.csv_yol != "":
			var ilk := FileAccess.get_file_as_string(app._pano.csv_yol).split("\n")[0]
			_kontrol("CSV başlığında token sütunları", ilk.find("Token") >= 0 or ilk.find("Tokens") >= 0)
	# eski sekmeler bozulmadı
	app._pano.sekme_ayarla(0)
	await _topla([app._pano, app._pano._ic])
	_kontrol("sekme 0'da token gövdesi yok", not _icerir(Dil.t("MODELLER · bugün")))
	app._pano.sekme_ayarla(3)
	app.geri()
	await _gecis_bekle()
	_kontrol("pano geri: plaza", app.gorunum == "plaza")

	# ============================================================ 2) Ekip ağacı: token payı + tur rozeti
	print("== Ekip ağacı")
	app.ekip_agaci_ac(kat_key)
	await _gecis_bekle()
	_kontrol("ekip ağacı açıldı", app.gorunum == "ekip")
	await _topla([app._ekip, app._ekip._ic])
	var kat_top := 0
	for m in dir_kat["managers"]:
		kat_top += int(bu["oturum"].get(String(m["id"]), {}).get("token", 0))
	var sat: Array = app._ekip._agac["satirlar"]
	var m_say := 0
	var tok_say := 0
	var rozet2 := 0
	var rozet3 := 0
	for s in sat:
		if String(s["tur"]) == "mudur":
			m_say += 1
			var mid := String(s["mid"])
			var t := int(bu["oturum"].get(mid, {}).get("token", 0))
			var ayni_kat := false
			for m in dir_kat["managers"]:
				ayni_kat = ayni_kat or String(m["id"]) == mid
			if t > 0:
				tok_say += 1
				var beklenen := PuantajPano.token_pay(t, kat_top) if ayni_kat else Bekleme.token_metni(t)
				_yeni_yazi("düğüm %s" % String(s["ad"]), beklenen, 11)
		else:
			var ts := int((s["w"] as Dictionary).get("tur_say", 1))
			if ts >= 2:
				var rt := Dil.t("%d. tur") % ts
				if _yeni_yazi("işçi rozeti %s" % String(s["ad"]), rt, 11):
					var ky := _yazi(rt, 11)
					if ts >= 3:
						rozet3 += 1
						_kontrol("%s rozeti kehribar (Bekleme.KEHRIBAR_KOYU)" % rt, ky["bg"] == Bekleme.KEHRIBAR_KOYU)
					else:
						rozet2 += 1
						_kontrol("%s rozeti kehribar DEĞİL" % rt, ky["bg"] != Bekleme.KEHRIBAR_KOYU)
			else:
				_kontrol("tur_say 1: %s için rozet yok" % String(s["ad"]), not _icerir(Dil.t("%d. tur") % 1))
	_kontrol("ağaçta token'lı müdür düğümü var (%d/%d)" % [tok_say, m_say], tok_say >= 2)
	_kontrol("fikstürde 2. tur ve 3+ tur rozeti var (%d, %d)" % [rozet2, rozet3], rozet2 >= 1 and rozet3 >= 1)
	_kontrol("ağaç 15 düğümü aşmaz (%d), kart sığıyor" % sat.size(), sat.size() <= 15 and app._ekip.size == Vector2(420, 660))
	_yeni_yazi("Brifing düğmesi", Dil.t("Brifing"), 12)
	await _kaydet("ekip_token")

	# ============================================================ 3) Günün brifingi
	print("== Brifing")
	_kontrol("Brifing düğmesi hedefi var", app._ekip.brifing_r.size.x > 0.0)
	await _tikla(app._ekip.brifing_r.get_center() + app._ekip._ic.position)
	_kontrol("Brifing düğmesi -> brifing görünümü (%s)" % app.gorunum, app.gorunum == "brifing" and app._brifing.visible and not app._ekip.visible)
	await _brifing_dogrula(d, bu, bugun, kat_key, kat_top, false, "brifing")
	app.geri()
	await _gecis_bekle()
	_kontrol("brifing geri -> ekip ağacı (%s)" % app.gorunum, app.gorunum == "ekip" and app._ekip.visible and not app._brifing.visible)
	app.geri()
	await _gecis_bekle()
	_kontrol("ekip geri -> plaza", app.gorunum == "plaza")
	# --- en çok şeritli kat (TR Fluff Frenzy, EN Space Cat): teslim + ek tur + bekleyen tam doğrulama
	var en_kat := kat_key
	var en_say := -1
	for fl in d["floors"]:
		var sy := Zincir.brifing(fl, bu["oturum"], pz.gun_epoch(bugun), pz.gun_epoch(bugun) + 86400.0).size()
		if sy > en_say:
			en_say = sy
			en_kat = String(fl["key"])
	app.brifing_ac(en_kat)
	await _gecis_bekle()
	var en_kat_top := 0
	for m in _kat_bul(d, en_kat)["managers"]:
		en_kat_top += int(bu["oturum"].get(String(m["id"]), {}).get("token", 0))
	await _brifing_dogrula(d, bu, bugun, en_kat, en_kat_top, true, "brifing_serit", en_kat == kat_key)
	app.geri()
	await _gecis_bekle()
	# tepsi menüsü: "Günün brifingi"
	app._tepsi._doldur()
	_kontrol("tepsi menüsünde 'Günün brifingi' (id 7) ve 'Şeritte token satırı' (id 11)", app._tepsi.menu.get_item_index(7) >= 0 and app._tepsi.menu.get_item_index(11) >= 0)
	app._tepsi._calistir(7)
	await _gecis_bekle()
	_kontrol("tepsi 7 -> brifing (%s)" % app.gorunum, app.gorunum == "brifing")
	app.geri()
	await _gecis_bekle()
	_kontrol("tepsiden açılan brifing geri -> plaza (%s)" % app.gorunum, app.gorunum == "plaza")

	# ============================================================ 4) Detay: işçi tur rozeti
	print("== Detay rozeti")
	var detay_yapildi := 0
	for fl in d["floors"]:
		for m in fl["managers"]:
			var en_ts := 1
			for w in m.get("workers", []):
				en_ts = maxi(en_ts, int(w.get("tur_say", 1)))
			if en_ts >= 2 and detay_yapildi < 3:
				app.detay_ac(String(m["id"]))
				await _gecis_bekle()
				app._detay.scroll = 0.0
				await _topla([app._detay, app._detay._ic])
				for w in m["workers"]:
					var ts := int(w.get("tur_say", 1))
					if ts >= 2:
						var rt := Dil.t("%d. tur") % ts
						if _yeni_yazi("detay %s işçi %s" % [String(m["ad"]), String(w.get("id", ""))], rt, 11):
							var ky := _yazi(rt, 11)
							_kontrol("detay rozet rengi (tur %d)" % ts, (ky["bg"] == Bekleme.KEHRIBAR_KOYU) == (ts >= 3))
				if detay_yapildi == 0:
					app._detay.scroll = app._detay.max_scroll   # işçi satırları listenin altında
					await _kare(3)
					await _kaydet("detay_rozet")
				detay_yapildi += 1
				app.geri()
				await _gecis_bekle()
	_kontrol("rozetli işçisi olan müdür detayı denendi (%d)" % detay_yapildi, detay_yapildi >= 1)
	if app.gorunum != "plaza":
		app._gorunum_ayarla("plaza")
		await _gecis_bekle()

	# ============================================================ 5) Şerit: isteğe bağlı token satırı
	print("== Şerit token satırı")
	_kontrol("varsayılan serit_token kapalı (ayarlar.json)", app._serit_token_varsayilan() == false and app.serit_token == false)
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	s.fare_ustunde(true)
	app.olay_gorsel.sifirla()
	_ver(_guncel)
	await _bekle(0.8)
	var yuk0 := s.yuk
	var gen0 := s.genislik
	_kontrol("kapalıyken token satırı boş", s.token_satiri == "")
	await _kaydet_serit("serit_kapali")
	var beklenen_s := Dil.t("Bugün %s token · yönetici %s") % [Bekleme.token_metni(top), PuantajPano.yuzde(yo)]
	app.serit_token_ayarla(true)
	app._stok_t = -100.0
	app.yogunluk_uygula()
	await _bekle(0.8)
	_kontrol("açıkken satır: '%s'" % beklenen_s, s.token_satiri == beklenen_s)
	_kontrol("açıkken yükseklik/genişlik (tam mod) değişmez (%d/%d)" % [s.yuk, s.genislik], s.yuk == yuk0 and s.genislik == gen0)
	var ay: String = app._ayar_yol
	var kd = JSON.parse_string(FileAccess.get_file_as_string(ay))
	_kontrol("ayar kullanıcı dosyasına yazıldı (serit_token=true)", kd is Dictionary and bool(kd.get("serit_token", false)) == true)
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	s._yenile()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()
	_yeni_yazi("şerit token satırı", beklenen_s, 11)
	await _kaydet_serit("serit_acik")
	app.serit_token_ayarla(false)
	await _bekle(0.5)
	_kontrol("kapatınca satır yok, boyut aynı", s.token_satiri == "" and s.yuk == yuk0 and s.genislik == gen0)
	app.mod_uygula("plaza")
	await _bekle(1.0)
	_kontrol("plazaya dönüldü", app.gorunum == "plaza")

## Brifing kartı açıkken doğrular. siki: kat çok şeritli (ek tur, teslim, bekleyen >= 1 beklenir).
func _brifing_dogrula(d: Dictionary, bu: Dictionary, bugun: String, kat_key: String, kat_top: int, siki: bool, goruntu: String, tekrar := false) -> void:
	# tekrar: K2 kesimi, aynı kat/aynı brifing kartı daha önce (siki=false turunda) çizim kontrolüyle doğrulandı; yalnız sıkı sayısal kontroller kalır
	await _topla([app._brifing, app._brifing._ic])
	var kat_d := _kat_bul(d, kat_key)
	var gb := pz.gun_epoch(bugun)
	var bf := Zincir.brifing(kat_d, bu["oturum"], gb, gb + 86400.0)
	if not tekrar:
		_yeni_yazi("brifing başlığı", Dil.t("Günün brifingi · %s") % BrifingKarti.tarih_metni(bugun), 17)
	_kontrol("brifing kartı şerit satırları = Zincir.brifing (%d)" % bf.size(), app._brifing.sira.size() == bf.size() and (not siki or bf.size() >= 2))
	var tt := 0
	var tu := 0
	var tk := 0
	for k in bf:
		tt += int(bf[k]["teslim"])
		tu += int(bf[k]["tur"])
		tk += int(bf[k]["token"])
	_kontrol("brifing toplamı: teslim %d, ek tur %d, token %d" % [tt, tu, tk], int(app._brifing.toplam["teslim"]) == tt and int(app._brifing.toplam["tur"]) == tu and int(app._brifing.toplam["token"]) == tk and (tt > 0 or not siki) and tk == kat_top)
	_kontrol("fikstürde ek tur var (workers.tur_say)", tu >= 1 or not siki)
	var gorunen := 0
	for k in app._brifing.sira:
		var o: Dictionary = bf[k]
		var ozet := BrifingKarti.ozet_metni(int(o["teslim"]), int(o["tur"]), int(o["token"]))
		if tekrar:
			continue
		if _yeni_yazi("şerit %s" % PuantajPano.serit_adi(String(k)), ozet, 12):
			gorunen += 1
		if not (o["bekleyen"] as Array).is_empty():
			var hepsi := true
			for ad in o["bekleyen"]:
				hepsi = hepsi and _icerir(String(ad))
			_kontrol("şerit %s: bekleyen adları çizildi %s" % [String(k), str(o["bekleyen"])], hepsi)
	if not tekrar:
		_kontrol("brifing satırları kart içinde çizildi (%d/%d)" % [gorunen, app._brifing.sira.size()], gorunen == app._brifing.sira.size())
	var bek_toplam := 0
	for k in bf:
		bek_toplam += (bf[k]["bekleyen"] as Array).size()
	_kontrol("fikstürde bekleyen müdür var (%d)" % bek_toplam, bek_toplam >= 1 or not siki)
	await _kaydet(goruntu)
