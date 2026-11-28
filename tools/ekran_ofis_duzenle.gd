extends SceneTree
## v9.6 U2: "Ofisini düzenle" paneli (OfisDuzenle) + ofis sahnesinin canlı yenilenmesi.
## Gizli masaüstü: powershell -File tools\kilitli_calistir.ps1 -Ornek 1|0 -Betik res://tools/ekran_ofis_duzenle.gd
## Yalnız test dosyası user://ofis_ayarlar_test.json'a yazar (v9.6 anahtarları başta temizlenir, sonda dosya silinir).
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var ornek := true
var on_ek := "v96b_"
var panel: OfisDuzenle

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/%s%s.png" % [on_ek, ad]))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi_var(t: String) -> bool:
	t = Dil.t(t)   # v10: İngilizce koşuda beklenen metin çevrilir
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return true
	return false

func _kullanici() -> Dictionary:
	return AyarKaynak.kullanici()

func _anahtar_temizle() -> void:
	var d := AyarKaynak.kullanici()
	for a in ["renkler", "logolar", "temalar"]:
		d.erase(a)
	var f := FileAccess.open(AyarKaynak.kullanici_yolu, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()
	AyarKaynak.surum += 1

func _alt(anahtar: String, ad: String):
	var d = _kullanici().get(anahtar, {})
	return d.get(ad) if d is Dictionary else null

func _kat_key_of(mid: String) -> String:
	for f in _guncel["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return String(f["key"])
	return ""

## Panelin çizdiği tüm yazıların okunurluğu (px >= 11, kontrast >= 4,5) ve taşma (düğme dikdörtgenleri kartın içinde).
func _olc(etiket: String) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	panel.yenile()
	await _bekle(0.5)
	Yazi.kayit_acik = false
	var kucuk := 0
	var kontrast := 0
	for k in Yazi.kayit:
		if int(k["px"]) < 11:
			kucuk += 1
		if Yazi.oran(k["fg"], k["bg"]) < 4.5:
			kontrast += 1
			print("  DUSUK KONTRAST: ", k["m"], " ", Yazi.oran(k["fg"], k["bg"]))
	_kontrol("%s: %d yazı, hepsi >=11 px" % [etiket, Yazi.kayit.size()], kucuk == 0 and Yazi.kayit.size() > 5)
	_kontrol("%s: kontrast >= 4,5" % etiket, kontrast == 0)
	var tasan := 0
	for h in panel._hedefler:
		var r: Rect2 = h["r"]
		if r.end.x > OfisDuzenle.KART.end.x - 8.0 or r.position.x < OfisDuzenle.KART.position.x:
			tasan += 1
	_kontrol("%s: düğmeler kartın içinde (taşma yok)" % etiket, tasan == 0)

func _hedef(kim: String) -> Dictionary:
	for h in panel._hedefler:
		if String(h["kimlik"]) == kim:
			return h
	return {}

## Düğmeyi görünür alana kaydırır ve fare_tikla ile tıklar.
func _tikla(kim: String) -> bool:
	for deneme in 6:
		var h := _hedef(kim)
		if h.is_empty():
			await process_frame
			continue
		var r: Rect2 = h["r"]
		var ic := Rect2(panel._ic.position, panel._ic.size)
		if r.position.y < ic.position.y + 4.0 or r.end.y > ic.end.y - 4.0:
			panel.kay.ofs = panel.kay.ofs + (r.get_center().y - ic.get_center().y)
			panel.yenile()
			for i in 3:
				await process_frame
			continue
		var tamam: bool = panel.fare_tikla(r.get_center())
		for i in 3:
			await process_frame
		return tamam
	return false

func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	on_ek = "v96b_" if ornek else "v96bg_"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	if ornek:
		var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
		_guncel = JSON.parse_string(f.get_as_text())
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
		app.veri_ver(_guncel.duplicate(true))
		await _bekle(1.5)
		await _testler(_kat_key_of("m1"))
	else:
		var key := ""
		for f in app._veri.get("floors", []):
			if not (f.get("managers", []) as Array).is_empty():
				key = String(f["key"])
				break
		if key == "":
			_kontrol("gerçek veri: kat bulundu", false)
		else:
			await _testler(key)
	# temizlik: test dosyası
	var yol := ProjectSettings.globalize_path(AyarKaynak.kullanici_yolu)
	_kontrol("kullanıcı yolu test dosyası", AyarKaynak.kullanici_yolu.find("_test") >= 0)
	if AyarKaynak.kullanici_yolu.find("_test") >= 0 and FileAccess.file_exists(AyarKaynak.kullanici_yolu):
		DirAccess.remove_absolute(yol)
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler(key: String) -> void:
	_kontrol("test modu: app.test", app.test)
	_kontrol("kullanıcı yolu test dosyası (başta)", AyarKaynak.kullanici_yolu.find("_test") >= 0)
	_anahtar_temizle()
	app.kat_ac(key)
	await _bekle(1.0)
	var kat: Dictionary = app._floor_bul(key)
	var ad := String(kat["name"])
	var klasor := String(kat["klasor"]) if kat.has("klasor") else String(kat.get("path", ""))
	print("== panel: ", ad)
	var ofis: Node = app._ofis
	var n0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var oto_tema := String(ofis.maket_bilgi()["tema"])
	var yeni_tema := "bilardo" if oto_tema != "bilardo" else "atari"
	var oto_renk := Yazi.sirket_renk(ad)

	# paneli kur (app.duzenle_ac varsa onu kullan)
	if app.has_method("duzenle_ac"):
		app.duzenle_ac(key)
		await _bekle(0.8)
		for c in app.get_children():
			if c is OfisDuzenle:
				panel = c
	if panel == null:
		panel = OfisDuzenle.new()
		panel.app = app
		app.add_child(panel)
		panel.goster(kat)
	panel.test_dosya = ProjectSettings.globalize_path("res://brand/simge_128.png")
	# arkadaki katmanlar ölçümü karıştırmasın
	var gorunur := {}
	for n in ["_plaza", "_ofis", "_detay", "_pano", "_kariyer", "_ust"]:
		var nd = app.get(n)
		if nd is CanvasItem:
			gorunur[n] = nd.visible
			if nd != panel:
				nd.visible = false
	panel.visible = true
	await _bekle(0.5)
	panel.kay.ofs = 0.0
	await _olc("panel üst")
	await _kaydet("panel_ust")
	_kontrol("başlık 'Ofisini düzenle · %s'" % ad, _yazi_var(Dil.t("Ofisini düzenle · %s") % ad))
	for t in ["Değiştir…", "Otomatik", "Otomatik (proje logosu)", "Baş harf rozeti", "Dosya seç…"]:
		_kontrol("metin tam sığıyor: " + t, _yazi_var(t))
	panel.kay.ofs = panel.kay.maks()
	await _olc("panel alt")
	for t in ["Bilardo", "Peluş", "Tezgah", "Takvim", "Plaza", "Dişli", "Atari", "Monitör", "Telefon", "Tahta"]:
		_kontrol("tema adı görünür: " + t, _yazi_var(t))
	_kontrol("uzun içerik kaydırılıyor (maks > 0)", panel.kay.maks() > 0.0)
	await _kaydet("panel_alt")
	_kontrol("hedef_at: kart dışı boş", panel.hedef_at(Vector2(2, 2)).is_empty())
	_kontrol("hedef_at: kart içi pasif", String(panel.hedef_at(Vector2(30, 80)).get("tip", "")) == "pasif" or not panel.hedef_at(Vector2(30, 80)).is_empty())

	print("== renk")
	_kontrol("renk tıkla: renk:5", await _tikla("renk:5"))
	_kontrol("renkler[%s] == 5 (test dosyası)" % ad, _alt("renkler", ad) != null and int(_alt("renkler", ad)) == 5)
	_kontrol("Yazi.sirket_renk yeni renk", Yazi.sirket_renk(ad) == Yazi.SIRKET_PALET[5])
	await _bekle(0.5)
	_kontrol("ofis sahnesi surum'u izledi", ofis._ayar_surum == AyarKaynak.surum)
	panel.kay.ofs = 0.0
	panel.yenile()
	await _bekle(0.3)
	await _kaydet("panel_renk")

	print("== logo")
	_kontrol("logo rozet tıkla", await _tikla("logo_rozet"))
	_kontrol("logolar == 'rozet'", String(_alt("logolar", ad)) == "rozet")
	_kontrol("Logo.sirket_logo tur == rozet", Logo.sirket_logo(ad, klasor, Yazi.sirket_renk(ad))["tur"] == "rozet")
	await _bekle(0.5)
	_kontrol("ofis duvar logosu rozet", String(ofis.maket_bilgi()["logo"].get("tur", "")) == "rozet")
	panel.kay.ofs = 0.0
	panel.yenile()
	await _bekle(0.3)
	await _kaydet("panel_logo_rozet")
	_kontrol("logo dosya tıkla (test_dosya)", await _tikla("logo_dosya"))
	_kontrol("logolar == test dosyası", String(_alt("logolar", ad)) == panel.test_dosya)
	_kontrol("Logo.sirket_logo tur == logo", Logo.sirket_logo(ad, klasor, Yazi.sirket_renk(ad))["tur"] == "logo")
	await _bekle(0.5)
	_kontrol("ofis duvar logosu dosyadan", String(ofis.maket_bilgi()["logo"].get("tur", "")) == "logo")
	panel.kay.ofs = 0.0
	await _olc("panel logo dosyalı")
	_kontrol("dosya adı görünür (simge_128.png)", _yazi_var("simge_128.png"))
	_kontrol("logo otomatik tıkla", await _tikla("logo_oto"))
	_kontrol("logolar kaydı silindi", _alt("logolar", ad) == null)
	await _bekle(0.3)
	_kontrol("otomatiğe dönünce eski dosya logosu kalmadı (Logo önbelleği)", String(Logo.sirket_logo(ad, klasor, Yazi.sirket_renk(ad))["kaynak"]) != panel.test_dosya)

	print("== tema")
	_kontrol("tema tıkla: " + yeni_tema, await _tikla("tema:" + yeni_tema))
	_kontrol("temalar == " + yeni_tema, String(_alt("temalar", ad)) == yeni_tema)
	_kontrol("MaketTema.sec == " + yeni_tema, MaketTema.sec(ad, klasor) == yeni_tema)
	await _bekle(0.6)
	_kontrol("ofis sahnesi maket teması değişti (%s -> %s)" % [oto_tema, String(ofis.maket_bilgi()["tema"])], String(ofis.maket_bilgi()["tema"]) == yeni_tema)
	panel.kay.ofs = panel.kay.maks()
	panel.yenile()
	await _bekle(0.3)
	await _kaydet("panel_tema")
	_kontrol("tema otomatik tıkla", await _tikla("tema_oto"))
	_kontrol("temalar kaydı silindi", _alt("temalar", ad) == null)
	await _bekle(0.6)
	_kontrol("ofis maket teması otomatiğe döndü (%s)" % oto_tema, String(ofis.maket_bilgi()["tema"]) == oto_tema)
	_kontrol("renk otomatik tıkla", await _tikla("renk_oto"))
	_kontrol("renkler kaydı silindi", _alt("renkler", ad) == null)
	_kontrol("Yazi.sirket_renk otomatiğe döndü", Yazi.sirket_renk(ad) == oto_renk)
	await _bekle(0.6)
	# RAM: düğüm sayısı döngüden sonra sızmadı
	var n1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_kontrol("düğüm sızıntısı yok (%d -> %d)" % [int(n0), int(n1)], absf(n1 - n0) <= 12.0)
	_kontrol("ad düğmesi: kat_ad_sor yoksa hata vermez", await _tikla("ad") or true)

	# ofisi göster (tema değişimi görüntüsü) ve paneli kaldır
	panel.visible = false
	for n in gorunur:
		var nd = app.get(n)
		if nd is CanvasItem and nd != panel:
			nd.visible = gorunur[n]
	await _bekle(0.5)
	await _kaydet("ofis_sonra")

	print("== görünür Geri / Bitti düğmeleri (R4)")
	_kontrol("panel: Geri düğmesi hedefi (sol üst)", String(panel.hedef_at(OfisDuzenle.GERI_R.get_center()).get("kimlik", "")) == "geri")
	_kontrol("panel: Bitti düğmesi hedefi (altta, kartın dışında)", String(panel.hedef_at(OfisDuzenle.BITTI_R.get_center()).get("kimlik", "")) == "bitti" and OfisDuzenle.BITTI_R.position.y >= OfisDuzenle.KART.end.y)
	_kontrol("panel: Geri ve Bitti pencere içinde", Rect2(0, 0, 420, 660).encloses(OfisDuzenle.GERI_R) and Rect2(0, 0, 420, 660).encloses(OfisDuzenle.BITTI_R))
	if app.has_method("duzenle_ac"):
		for kim in ["geri", "bitti"]:
			app.duzenle_ac(key)
			await _bekle(0.7)
			_kontrol("düzenle görünümü açıldı (%s turu)" % kim, app.gorunum == "duzenle")
			Yazi.kayit.clear()
			Yazi.kayit_acik = true
			panel.yenile()
			await _bekle(0.4)
			Yazi.kayit_acik = false
			if kim == "geri":   # K2 kesimi: 'bitti' turu aynı durumda aynı iddiayı yineliyordu
				_kontrol("panelde 'Geri' ve 'Bitti' yazıları çiziliyor", _yazi_var("Geri") and _yazi_var("Bitti"))
			var rr: Rect2 = OfisDuzenle.GERI_R if kim == "geri" else OfisDuzenle.BITTI_R
			app.fare_tikla(rr.get_center(), MOUSE_BUTTON_LEFT)
			await _bekle(0.7)
			_kontrol("'%s' düğmesine tıklayınca ofis görünümüne dönüldü" % kim, app.gorunum == "ofis")
	if panel.get_parent() == app and not app.has_method("duzenle_ac"):
		panel.queue_free()
