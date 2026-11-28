extends SceneTree
## Ofis v5/v6 testi (etiketli düğmeler, ipucu, şerit ⌂ Plaza, Boşver, isimler, ad değiştirme, hep üstte).
## YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_menu_dugme.gd -Zaman 200
## Çıktı: shots/v6_*.png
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
	return ProjectSettings.globalize_path("res://shots/v6_%s.png" % ad)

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

func _ayar_oku() -> Dictionary:
	if not FileAccess.file_exists(app._ayar_yol):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(app._ayar_yol))
	return d if d is Dictionary else {}

func _ayar_yaz(d: Dictionary) -> void:
	var f := FileAccess.open(app._ayar_yol, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

func _kisi_rect(mid: String, wid: String) -> Rect2:
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["mid"]) == mid and String(e["kd"]["wid"]) == wid:
				return e["rect"]
	return Rect2()

func _dugme(kod: String) -> Rect2:
	for d in app._dugmeler():
		if d["kod"] == kod:
			return d["rect"]
	return Rect2()

func _tik(ekran_x: float, ekran_y: float) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(ekran_x, ekran_y)
	return ev

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")   # v9d: varsayilan kapali; bu test kesit gorunumunu varsayar
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	# v10.2: FF katinda 4 mudur (m1 m2 m6 m8) plazadaki 4 masayi doldurur ve isciler gorunmez; bu test isci kisilerini plazada bekler -> m8 (bos, iscisiz) testte dusurulur
	for fl in taban["floors"]:
		fl["managers"] = (fl["managers"] as Array).filter(func(m): return String(m["id"]) != "m8")
	_guncel = taban
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel
	app._olaylar.dogrulama_sn = 0.0
	app.test_ust_zorla = true
	# test ayar dosyasını temizle (önceki koşudan kalan isim/boşver kayıtları)
	var ay := _ayar_oku()
	ay.erase("isimler")
	ay.erase("bosverilen")
	ay["surum"] = 5
	ay["ust"] = true
	ay["mod"] = "plaza"
	_ayar_yaz(ay)
	app.bosverilen = {}
	app.hep_ustte = true
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false}
	app.ses_acik = false
	app.kart_konum = "sag_ust"
	Isimler.yukle(app._ayar_yol)
	_ver(_kopya())
	await _bekle(1.0)
	print("TEST=", app.test, " MOD=", app.mod, " pencere=", DisplayServer.window_get_size())
	_kontrol("plaza modunda acildi", app.mod == "plaza" and app._plaza != null)

	# ---------------- İsimler (varsayılanlar)
	var d := _kopya()
	Isimler.isle(d)
	_kontrol("isim: Fluff Frenzy muduru Geronimo", _mud(d, "m1")["kisi_ad"] == "Geronimo")   # v10.2: kisi adi kisi_ad'da; ad rol birincil
	_kontrol("isim: ikinci oturum yardimci 1", _mud(d, "m2")["kisi_ad"] == "Geronimo #%d" % int(_mud(d, "m2")["sira"]) and int(_mud(d, "m2")["sira"]) >= 2)
	_kontrol("isim: MarketSuite Morgan", _mud(d, "m3")["ad"] == "Morgan")
	_kontrol("isim: Ugrak Ugur Bey", _mud(d, "m4")["ad"] == "Ruby")
	_kontrol("isim: asset-ustasi Poligon Pinar", _isci(d, "w1")["ad"] == "Iris")
	_kontrol("isim: test-kosucu Kirici Kazim", _isci(d, "w2")["ad"] == "Otto")
	_kontrol("isim: tarayici Pip", _isci(d, "w3")["ad"] == "Pip")
	_kontrol("isim: kidemli Profesor Tuncay", _isci(d, "w4")["ad"] == "Ada")
	_kontrol("isim: general-purpose Sam", _isci(d, "w5")["ad"] == "Sam")
	_kontrol("isim: uygulayici Max", _isci(d, "w6")["ad"] == "Max")
	_kontrol("isim: Explore Sam", _isci(d, "w7")["ad"] == "Sam")
	var d2 := {"floors": [{"name": "Bilinmeyen Sirket X", "managers": [{"id": "z1", "state": "idle", "workers": []}]}]}
	Isimler.isle(d2)
	var havuz_ad: String = d2["floors"][0]["managers"][0]["ad"]
	var d3 := d2.duplicate(true)
	Isimler.isle(d3)
	_kontrol("isim: diger sirket havuzdan, tohumlu ve tutarli", havuz_ad in Isimler.VARSAYILAN["havuz"] and d3["floors"][0]["managers"][0]["ad"] == havuz_ad)
	_kontrol("isim: rol etiketi 2. masa", String(_mud(d, "m2").get("rol", "")) == "Şerit yöneticisi" and Isimler.rol_etiketi(2) == "Müdür (2. masa)")   # v10.2: şerit müdürü rolü "Şerit yöneticisi"
	_kontrol("isim: uygulama verisine yazildi", String(app._mudur_bul("m1").get("kisi_ad", "")) == "Geronimo" and String(app._mudur_bul("m1").get("ad", "")) == "A · Oynanış")

	# ---------------- Plaza: etiketli düğmeler
	_kontrol("hep ustte varsayilan ACIK", app.hep_ustte == true)
	app.fare_hareket(Vector2(330, 560))
	await _bekle(0.3)
	var dl: Array = app._dugmeler()
	var etiketler: Array = []
	for x in dl:
		etiketler.append(x["etiket"])
	# v10.7: etiketsiz dugmeler (min/x hep simge). TR: 5 etiket de gorunur; EN: en cok 1 etiket (Sabitle) simgeye duser.
	var etiketsiz: Array = []
	for x in dl:
		if String(x["etiket"]) == "" and not (x["kod"] in ["min", "x"]):
			etiketsiz.append(x["kod"])
	_kontrol("duglemeler: kodlar sirali (7 dugme)", dl.map(func(x): return x["kod"]) == ["serit", "bildirim", "puantaj", "ekip", "pin", "min", "x"])
	if Dil.kod == "en":
		_kontrol("duglemeler v10.7: EN etiketsiz <= 1 (%s)" % str(etiketsiz), etiketsiz.size() <= 1 and (etiketsiz.is_empty() or etiketsiz[0] == "pin"))
	else:
		_kontrol("duglemeler v10.7: TR 5 etiket de gorunur (etiketsiz %s)" % str(etiketsiz), etiketsiz.is_empty())
	var son_r: Rect2 = dl[dl.size() - 1]["rect"]
	_kontrol("duglemeler v10.7: son dugme sag kenari <= 420-4 (%.1f)" % son_r.end.x, son_r.end.x <= 416.0)
	var ust_uste := false
	for i in dl.size():
		for j in range(i + 1, dl.size()):
			if (dl[i]["rect"] as Rect2).intersects(dl[j]["rect"]):
				ust_uste = true
	_kontrol("duglemeler v10.7: ust uste binmiyor", not ust_uste)
	var sigiyor := true
	for i in dl.size():
		var r: Rect2 = dl[i]["rect"]
		if r.position.x < 0 or r.end.x > 420 or r.position.y < 0:
			sigiyor = false
		if i > 0 and r.position.x < (dl[i - 1]["rect"] as Rect2).end.x:
			sigiyor = false
	_kontrol("duglemeler: pencereye sigiyor, cakismiyor", sigiyor)
	await _kaydet("plaza_dugmeler")
	# ipucu: Sabitle üstüne gel
	app.fare_hareket(_dugme("pin").get_center())
	await _bekle(0.3)
	_kontrol("ipucu: sabitle hover", app._dugme_hover == "pin" and app._ipucu_metni("pin").contains("AÇIK"))
	await _kaydet("ipucu")
	app.fare_hareket(_dugme("serit").get_center())
	await _bekle(0.2)
	await _kaydet("ipucu_serit")
	app.fare_hareket(Vector2(210, 330))

	# ---------------- Hep üstte bayrağı
	app.hep_ustte_ayarla(true)
	var ust_acik := DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP)
	_kontrol("hep ustte: bayrak acik", ust_acik)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_kontrol("hep ustte: odak kaybinda bayrak geri konur", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
	app._tara()
	_kontrol("hep ustte: tarama turunda da korunur", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP))
	# Sabitle düğmesi tıklaması
	app.fare_tikla(_dugme("pin").get_center(), MOUSE_BUTTON_LEFT)
	_kontrol("sabitle dugmesi: kapandi", app.hep_ustte == false)
	await _kaydet("plaza_sabit_kapali")
	app.fare_tikla(_dugme("pin").get_center(), MOUSE_BUTTON_LEFT)
	_kontrol("sabitle dugmesi: tekrar acildi", app.hep_ustte == true)
	# v5 geçişi: eski ayar dosyasında ust:false, surum yok -> bir kez açılır; surum 5 + ust:false -> kapalı kalır
	var eski := _ayar_oku()
	eski.erase("surum")
	eski["ust"] = false
	_ayar_yaz(eski)
	app.hep_ustte = false
	app._ayar_yukle()
	_kontrol("v5 gecisi: eski dosyada kapali ayar bir kez acilir", app.hep_ustte == true and app._surum_gecis)
	app._ayar_kaydet()
	eski = _ayar_oku()
	eski["ust"] = false
	_ayar_yaz(eski)
	app._ayar_yukle()
	_kontrol("v5 gecisi: sonra kullanicinin secimi gecerli", app.hep_ustte == false)
	app.hep_ustte_ayarla(true)
	_kontrol("hep ustte geri acik", app.hep_ustte == true)

	# ---------------- Boşver akışı (menü)
	var kat_f: Dictionary = app._floor_bul("C--Users-pc-oyun-pelus")
	_kontrol("bosver: once 1 bekleyen", Detay.kat_sayilari(kat_f)["bekleyen"] == 1)
	var mr := _kisi_rect("m2", "")
	_kontrol("bosver: bekleyen mudurun rect'i var", mr.size.x > 0.0)
	app.fare_hareket(mr.get_center())
	app.menu_ac(mr.get_center())
	await _bekle(0.3)
	var adlar: Array = []
	for o in app._menu_ogeler:
		adlar.append(o["ad"])
	print("menu ogeleri: ", adlar)
	_kontrol("bosver: menude 'Bosver (cevap gerekmiyor)' ve 'Adini degistir...'", "Boşver (cevap gerekmiyor)" in adlar and "Adını değiştir…" in adlar)
	await _kaydet("bosver_menu")
	# çalışıyor müdürde Boşver yok
	app._menu_acik = false
	var m1r := _kisi_rect("m1", "")
	app.menu_ac(m1r.get_center())
	var adlar1: Array = []
	for o in app._menu_ogeler:
		adlar1.append(o["ad"])
	_kontrol("bosver: calisan mudurde Bosver yok", not ("Boşver (cevap gerekmiyor)" in adlar1))
	app._menu_acik = false
	app._menu_calistir("bosver:m2")
	await _bekle(0.8)
	_kontrol("bosver: durum Bitti (idle)", app._mudur_bul("m2")["state"] == "idle")
	kat_f = app._floor_bul("C--Users-pc-oyun-pelus")
	_kontrol("bosver: bekleyen sayaci dustu", Detay.kat_sayilari(kat_f)["bekleyen"] == 0)
	_kontrol("bosver: ayar dosyasina last_active ile yazildi", _ayar_oku().get("bosverilen", {}).get("m2", -1.0) == 1795599100.0)
	await _kaydet("bosver_sonra")
	_ver(_kopya())   # veri m2'yi hala waiting veriyor: kayit sayesinde Bitti kalir
	await _bekle(0.4)
	_kontrol("bosver: ayni veride Bitti kalir", app._mudur_bul("m2")["state"] == "idle")
	# şerit sayacı
	app.mod_uygula("serit")
	await _bekle(1.0)
	_kontrol("bosver: serit '!' sayaci 0", app._serit.bekleyen == 0)
	app.mod_uygula("plaza")
	await _bekle(1.6)
	# yeniden etkinleşme: last_active ilerler, waiting kalır -> kayıt düşer, "!" geri gelir
	var yd := _kopya()
	_mud(yd, "m2")["last_active"] = 1795599900.0
	_ver(yd)
	await _bekle(0.4)
	_kontrol("bosver: yeniden etkinlesince kayit dustu", not app.bosverilen.has("m2") and not _ayar_oku().get("bosverilen", {}).has("m2"))
	_kontrol("bosver: '!' (bekleyen) geri geldi", app._mudur_bul("m2")["state"] == "waiting" and Detay.kat_sayilari(app._floor_bul("C--Users-pc-oyun-pelus"))["bekleyen"] == 1)

	# ---------------- Boşver: detay düğmesi
	app.detay_ac("m2")
	await _bekle(0.9)
	_kontrol("detay: bekleyen oturumda Bosver dugmesi gorunur", app.gorunum == "detay" and app._detay.bosver_aktif())
	await _kaydet("detay_bosver")
	var h: Dictionary = app._detay.hedef_at(Detay.BOSVER_R.get_center())
	_kontrol("detay: dugme hedef olarak bulunur", String(h.get("tip", "")) == "bosver")
	app.fare_hareket(Detay.BOSVER_R.get_center())
	_kontrol("detay: hover kimligi", app._detay.hover == "bosver")
	app.fare_tikla(Detay.BOSVER_R.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	_kontrol("detay: Bosver tiklaninca Bitti", app._mudur_bul("m2")["state"] == "idle" and not app._detay.bosver_aktif())
	app.geri()
	await _bekle(0.8)
	yd = _kopya()
	_mud(yd, "m2")["last_active"] = 1795599950.0
	_ver(yd)
	await _bekle(0.5)
	_kontrol("bosver: ikinci kez de duser", not app.bosverilen.has("m2") and app._mudur_bul("m2")["state"] == "waiting")

	# ---------------- İsimler görünür: hover kartı, ofis, detay
	app.fare_hareket(Vector2(210, 330))
	var kr := _kisi_rect("m1", "")
	app.fare_hareket(kr.get_center())
	await _bekle(0.3)
	_kontrol("isim karti: plazada mudur hedefi", String(app._hedef.get("mid", "")) == "m1" and String(app._hedef.get("wid", "")) == "")
	await _kaydet("isim_kart")
	var wr := _kisi_rect("m1", "w1")
	app.fare_hareket(wr.get_center())
	await _bekle(0.3)
	_kontrol("isim karti: plazada isci hedefi", String(app._hedef.get("wid", "")) == "w1")
	await _kaydet("isim_kart_isci")
	app.fare_hareket(Vector2(210, 330))
	app.kat_ac("C--Users-pc-oyun-pelus")
	await _bekle(1.2)
	await _kaydet("ofis_isimler")
	app.detay_ac("m1")
	await _bekle(1.0)
	await _kaydet("detay_isimler")
	app.geri()
	await _bekle(0.7)
	app.geri()
	await _bekle(0.7)
	_kontrol("plazaya donuldu", app.gorunum == "plaza")

	# ---------------- Ad değiştirme (işçi tipi)
	var w1r := _kisi_rect("m1", "w1")
	var tohum_once: int = Modeller.tohum_of("Iris")
	var tohum_kd := -1
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["wid"]) == "w1":
				tohum_kd = int(e["kd"]["tohum"])
	_kontrol("sprite tohumu isimden: Poligon Pinar", tohum_kd == tohum_once)
	app.menu_ac(w1r.get_center())
	var adlar2: Array = []
	for o in app._menu_ogeler:
		adlar2.append(o["ad"])
	_kontrol("ad degistir: isci menusunde var, Bosver yok", "Adını değiştir…" in adlar2 and not ("Boşver (cevap gerekmiyor)" in adlar2))
	app._menu_acik = false
	app._menu_calistir("isim:m1:w1")
	await _bekle(0.8)
	await _kare(4)
	_kontrol("ad degistir: metin kutusu acildi", app._isim_w != null and app._isim_w.visible and app._isim_le != null)
	_kaydet_img(app._isim_w.get_texture().get_image(), "isim_degistir")
	app._isim_le.text = "Pınar Hanım"
	app._isim_le.text_submitted.emit("Pınar Hanım")
	await _bekle(1.2)
	_kontrol("ad degistir: pencere kapandi", app._isim_w == null)
	_kontrol("ad degistir: tum asset-ustasi calisanlari yeni ad", _isci_ad_testi("asset-ustasi") == "Pınar Hanım")
	var iz: Dictionary = _ayar_oku().get("isimler", {})
	_kontrol("ad degistir: user ayarina yazildi (isimler.isci)", iz.get("isci", {}).get("asset-ustasi", "") == "Pınar Hanım")
	tohum_kd = -1
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["wid"]) == "w1":
				tohum_kd = int(e["kd"]["tohum"])
	_kontrol("ad degistir: sprite tohumu yeni isimden", tohum_kd == Modeller.tohum_of("Pınar Hanım") and tohum_kd != tohum_once)
	# kalıcılık: yeniden yükleme
	Isimler.harita = {}
	Isimler.yukle(app._ayar_yol)
	_kontrol("ad degistir: yeniden yuklemede korunur ve varsayilani ezer", Isimler.isci_ad("asset-ustasi") == "Pınar Hanım")
	# müdür adı değiştir + varsayılana dön
	app._menu_calistir("isim:m1:")
	await _bekle(0.6)
	app._isim_le.text_submitted.emit("Gerçek Geronimo")
	await _bekle(1.0)
	_kontrol("ad degistir: mudur adi + yardimci eki", app._mudur_bul("m1")["kisi_ad"] == "Gerçek Geronimo" and app._mudur_bul("m2")["kisi_ad"] == "Gerçek Geronimo #%d" % int(app._mudur_bul("m2")["sira"]))
	app._menu_calistir("isim:m1:")
	await _bekle(0.6)
	app._isim_le.text_submitted.emit("")
	await _bekle(1.0)
	_kontrol("ad degistir: bos birakinca varsayilan Geronimo", app._mudur_bul("m1")["kisi_ad"] == "Geronimo")
	app._menu_calistir("isim:m1:w1")
	await _bekle(0.6)
	app._isim_le.text_submitted.emit("")
	await _bekle(1.0)
	_kontrol("ad degistir: isci varsayilana dondu", _isci_ad_testi("asset-ustasi") == "Iris")
	# Esc ile vazgeç
	app._menu_calistir("isim:m1:")
	await _bekle(0.6)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	app._isim_w.push_input(esc)
	await _bekle(0.4)
	_kontrol("ad degistir: Esc vazgecer", app._isim_w == null and app._mudur_bul("m1")["kisi_ad"] == "Geronimo")

	# ---------------- Bildirim kartı: isimli ("Geronimo: bitti, seni bekliyor")
	app._bildirim.kal_sn = 2.5
	var k0: int = app._bildirim.kart_say
	_ver(_kopya())
	await _bekle(0.4)
	d = _kopya()
	_mud(d, "m1")["state"] = "waiting"
	_mud(d, "m1")["soru"] = "Devam edeyim mi?"
	for ww0 in _mud(d, "m1")["workers"]:
		ww0["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_ver(d)
	await _bekle(1.0)
	await _kare(4)
	_kontrol("kart: acildi", app._bildirim.kart_say == k0 + 1 and app._bildirim.pencere != null)
	var ic: Dictionary = Kart.icerik(app._bildirim.kart.olay)
	_kontrol("kart: Geronimo bekliyor", String(ic["alt"]).begins_with(String(app._mudur_bul("m1")["ad"]) + " bekliyor"))   # v10.2: kartta rol birincil ad
	_kontrol("kart: plaza modunda kart uzerinde ⌂ penceresi yok", app._bildirim.dugme_pencere == null)
	_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_geronimo")
	await _bekle(3.2)

	# ---------------- Şerit: isimler + ⌂ Plaza düğmesi
	app.mod_uygula("serit")
	await _bekle(1.2)
	_ver(_kopya())
	await _bekle(0.5)
	_kontrol("serit: ana (tiklanir) pencere tutamak + Plaza duglemesi genisliginde", DisplayServer.window_get_size() == Vector2i(Serit.ALAN_W, Serit.YUK))
	_kontrol("serit: hap penceresi hala tiklama geciriyor", app._serit.pencere.mouse_passthrough)
	_kontrol("serit: isci adi 2. satir girdilerinde", app._serit.isler.any(func(j): return (j["satirlar"] as Array).any(func(x): return String(x["m"]).begins_with("Iris") or String(x["m"]).begins_with("Max"))))
	await _bekle(0.3)
	await _kare(3)
	_kaydet_img(app._serit.pencere.get_texture().get_image(), "serit_plaza_dugmesi")
	# hover görünümü (fare düğmenin üstünde)
	app._serit.plaza_hover(true)
	await _bekle(0.2)
	await _kare(3)
	_kaydet_img(app._serit.pencere.get_texture().get_image(), "serit_plaza_hover")
	app._serit.plaza_hover(false)
	# tutamak hâlâ sürüklenir, Plaza alanı sürüklemez
	app._input(_tik(10, 14))
	_kontrol("serit: tutamak basili -> surukleme baslar", app._serit._bas_basili)
	app._serit.tutamac_birak()
	app._input(_tik(50, 14))
	await _bekle(1.8)
	_kontrol("serit: 'Plaza' dugmesine tiklayinca plaza modu", app.mod == "plaza" and app._plaza != null)
	# olay satırı metni (isimli)
	app.mod_uygula("serit")
	await _bekle(1.0)
	_ver(_kopya())
	await _bekle(0.4)
	d = _kopya()
	_mud(d, "m1")["state"] = "waiting"
	_mud(d, "m1")["soru"] = "Devam edeyim mi?"
	for ww0 in _mud(d, "m1")["workers"]:
		ww0["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795598000.0 + float(Time.get_ticks_msec()) / 1000.0
	_ver(d)
	await _bekle(0.5)
	_kontrol("serit: olay satirinda isim", app._serit.olay_aktif() and String(app._serit._olay["metin"]).begins_with("Seni bekliyor"))
	await _kare(3)
	_kaydet_img(app._serit.pencere.get_texture().get_image(), "serit_olay_isim")
	await _bekle(4.5)

	# ---------------- Yalnız bildirim: kartın sağ üstünde ⌂
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	_ver(_kopya())
	await _bekle(0.4)
	k0 = app._bildirim.kart_say
	d = _kopya()
	_mud(d, "m1")["state"] = "waiting"
	_mud(d, "m1")["soru"] = "Devam edeyim mi?"
	for ww0 in _mud(d, "m1")["workers"]:
		ww0["state"] = "done"
	_mud(d, "m1")["last_active"] = 1795600002.0
	_ver(d)
	await _bekle(1.0)
	await _kare(4)
	_kontrol("bildirim modu: kart + ⌂ penceresi", app._bildirim.kart_say == k0 + 1 and app._bildirim.pencere != null and app._bildirim.dugme_pencere != null)
	_kontrol("bildirim modu: kart tiklama geciriyor, ⌂ gecirmiyor", app._bildirim.pencere.mouse_passthrough == not app.oturum_acilabilir("m1") and not app._bildirim.dugme_pencere.mouse_passthrough)
	var kimg: Image = app._bildirim.pencere.get_texture().get_image()
	var dimg: Image = app._bildirim.dugme_pencere.get_texture().get_image()
	kimg.blend_rect(dimg, Rect2i(Vector2i.ZERO, dimg.get_size()), Vector2i(Kart.W - KartDugme.W - 5, 5))
	_kaydet_img(kimg, "bildirim_kart_ev")
	_kontrol("bildirim modu: ⌂ penceresi kartin sag ustunde", (app._bildirim.dugme_pencere.position - app._bildirim.pencere.position) == Vector2i(Kart.W - KartDugme.W - 5, 5))
	var dw: Window = app._bildirim.dugme_pencere
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(12, 10)
	ev.global_position = ev.position
	dw.push_input(ev)
	await _bekle(1.8)
	if app.mod != "plaza":
		print("not: push_input ⌂ tiklamasini iletmedi; dogrudan tikla() deneniyor")
		for c in dw.get_children():
			if c is KartDugme:
				(c as KartDugme).tikla()
		await _bekle(1.8)
	_kontrol("bildirim modu: ⌂ tiklaninca plaza modu", app.mod == "plaza" and app._plaza != null)

	# ---------------- Lejant (yeni satır)
	app.lejant_ac()
	await _kaydet("lejant")
	app.lejant_kapat()

	var kotu := 0
	for r in sonuc:
		if not r[1]:
			kotu += 1
	print("OZET: ", sonuc.size() - kotu, "/", sonuc.size(), " kontrol tamam")
	# ayar dosyasını temiz bırak
	var son := _ayar_oku()
	son.erase("isimler")
	son.erase("bosverilen")
	son["mod"] = "plaza"
	_ayar_yaz(son)
	quit()

func _isci_ad_testi(tip: String) -> String:
	for f in app._veri["floors"]:
		for m in f["managers"]:
			for w in m["workers"]:
				if w["type"] == tip:
					return String(w["ad"])
	return ""
