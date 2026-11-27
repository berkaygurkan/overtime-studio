extends SceneTree
## Overtime v7 testi: şirket ataması, kaydırma (çubuk/sürükleme/tuşlar), şerit döngüsü + renk geçişi, bildirim kartı, geri dönüş yolları,
## markdown kalıntısı taraması. YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_serit_gezinme.gd -Zaman 240
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/ekran_serit_gezinme.gd -Zaman 240   (gerçek veri)
## Çıktı: shots/v7_*.png
var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var _son_kaydedilen := ""

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 6) -> void:
	for i in n:
		await process_frame

## v9a: sabit 0,45 sn duvar saati yerine görünüm geçişi (_gecis) bitene kadar bekle (en çok 4 sn).
func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/v7_%s.png" % ad)

func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _kaydet(ad: String) -> void:
	await _bekle(0.3)
	await _kare(4)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _kopya() -> Dictionary:
	return taban.duplicate(true)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _mud(d: Dictionary, id: String) -> Dictionary:
	for f in d["floors"]:
		for m in f["managers"]:
			if m["id"] == id:
				return m
	return {}

func _btn(p: Vector2, basili: bool, dugme := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = dugme
	ev.pressed = basili
	ev.position = p
	return ev

func _hareket(p: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	return ev

func _tus(k: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	return ev

func _ayar_oku() -> Dictionary:
	if not FileAccess.file_exists(app._ayar_yol):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(app._ayar_yol))
	return d if d is Dictionary else {}

func _ayar_yaz(d: Dictionary) -> void:
	var f := FileAccess.open(app._ayar_yol, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

func _veri_al() -> Dictionary:
	return app._veri

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")   # v9d: varsayilan kapali; bu test kesit gorunumunu varsayar
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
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
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": false, "takildi": false}
	if ornek:
		_guncel = taban
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
		app._tara()
	await _bekle(0.5)
	print("ORNEK=", ornek, " floors=", (_veri_al().get("floors", []) as Array).size())
	await _hepsi()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

func _hepsi() -> void:
	_marquee_birim()
	await _bolum_katlar()
	await _bolum_detay()
	await _bolum_ofis_liste()
	await _bolum_plaza_kaydirma()
	await _bolum_geri_yollar_gorunumler()
	await _bolum_serit()
	await _bolum_kart()
	await _bolum_geri_yol_modlar()
	await _bolum_metin_tarama()
	await _bolum_isim_degistir()

# ---------------------------------------------------------------- 1) katlar / tıklama / şirket ataması
func _kat_noktasi(k: Dictionary) -> Vector2:
	var poly: PackedVector2Array = k["front"]
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	for fy in [0.2, 0.35, 0.5, 0.65, 0.8, 0.12, 0.9]:
		for fx in [0.05, 0.12, 0.2, 0.3, 0.5, 0.7, 0.85, 0.93]:
			var p := Vector2(r.position.x + r.size.x * fx, r.position.y + r.size.y * fy)
			var h: Dictionary = app._plaza.hedef_at(p)
			if String(h.get("tip", "")) == "kat" and String(h.get("kat_key", "")) == String(k["key"]):
				return p
	return Vector2(-1, -1)

func _bolum_katlar() -> void:
	print("== katlar")
	var floors: Array = _veri_al().get("floors", [])
	var anahtarlar := {}
	for f in floors:
		anahtarlar[String(f["key"])] = true
	_kontrol("katlar: anahtarlar benzersiz (%d kat)" % floors.size(), anahtarlar.size() == floors.size())
	var tum_adlar := []
	for f in floors:
		tum_adlar.append(String(f["name"]))
	_not("kat adlari", tum_adlar)
	if not ornek:
		var ofis_kat := {}
		for f in floors:
			if String(f["name"]) == "Overtime Studio":
				ofis_kat = f
		_kontrol("Overtime Studio katı var", not ofis_kat.is_empty())
		var bu_var := false
		for m in ofis_kat.get("managers", []):
			if String(m.get("title", "")).to_lower().find("8-bit ofis") >= 0:
				bu_var = true
		_kontrol("bu oturum ('8-bit ofis…') Overtime Studio katında", bu_var)
		var ff_icinde := false
		for f in floors:
			if String(f["name"]) == "Fluff Frenzy":
				for m in f["managers"]:
					if String(m.get("title", "")).to_lower().find("8-bit ofis") >= 0:
						ff_icinde = true
		_kontrol("bu oturum Fluff Frenzy katında DEĞİL", not ff_icinde)
		var merkez_n := 0
		for f in floors:
			if String(f["name"]) in ["Merkez", "Ortak Ofis"]:
				merkez_n = (f["managers"] as Array).size()
		_not("Merkez oturum sayisi", merkez_n)
	# her katın kendi anahtarıyla açılması (kaydırarak hepsi)
	var acilan := 0
	var dogru := 0
	var nk := floors.size()
	for kaydir_say in maxi(1, nk - 4):
		await _kare(3)
		for k in app._plaza._katlar:
			var p := _kat_noktasi(k)
			if p.x < 0:
				continue
			app.fare_tikla(p, MOUSE_BUTTON_LEFT)
			await _gecis_bekle()
			acilan += 1
			var anah := String(k["key"])
			var ok: bool = app.gorunum == "ofis" and app._kat_key == anah and String(app._ofis.floor_d.get("key", "")) == anah and String(app._ofis.floor_d.get("name", "")) == String(k["ad"])
			if ok:
				dogru += 1
			else:
				print("  YANLIS: kat ", k["ad"], " key=", anah, " -> acilan=", app._ofis.floor_d.get("name", ""))
			app.geri()
			await _gecis_bekle()
		app.fare_tekerlek(-1)
		await _bekle(0.2)
	_kontrol("tıklama: her kat kendi ofisini açtı (%d/%d)" % [dogru, acilan], acilan > 0 and dogru == acilan)
	for i in nk:
		app.fare_tekerlek(1)
	await _bekle(0.2)
	# Merkez'e tıkla -> Merkez (gerçek veri)
	if not ornek:
		var hedef := ""
		for f in floors:
			if String(f["name"]) in ["Merkez", "Ortak Ofis"]:
				hedef = String(f["key"])
		var merkez_acildi := false
		if hedef != "":
			for dongu in nk:
				for k in app._plaza._katlar:
					if String(k["key"]) == hedef:
						var p2 := _kat_noktasi(k)
						if p2.x >= 0:
							app.fare_tikla(p2, MOUSE_BUTTON_LEFT)
							await _gecis_bekle()
							merkez_acildi = String(app._ofis.floor_d.get("name", "")) in ["Merkez", "Ortak Ofis"] and app._kat_key == hedef
							app.geri()
							await _gecis_bekle()
				if merkez_acildi:
					break
				app.fare_tekerlek(-1)
				await _bekle(0.2)
		_kontrol("Merkez'e tıklayınca MERKEZ açıldı", merkez_acildi)
		for i in nk:
			app.fare_tekerlek(1)
		await _bekle(0.2)
	# plazadan kişiye tıkla -> arkadaki diorama kişinin katı
	var kisi_ok := 0
	var kisi_say := 0
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			if String(e["kd"]["wid"]) != "":
				continue
			var r: Rect2 = e["rect"]
			app.fare_tikla(r.get_center(), MOUSE_BUTTON_LEFT)
			await _gecis_bekle()
			kisi_say += 1
			if app.gorunum == "detay" and String(app._ofis.floor_d.get("key", "")) == String(k["key"]) and app._kat_key == String(k["key"]):
				kisi_ok += 1
			app.geri()
			await _gecis_bekle()
			if app.gorunum != "plaza":
				app.geri()
				await _gecis_bekle()
	_kontrol("plazadan kişi: arkadaki diorama kişinin KENDİ katı (%d/%d)" % [kisi_ok, kisi_say], kisi_say > 0 and kisi_ok == kisi_say)
	# plazada katta en fazla 4 masa + "+N"
	var en_fazla_ok := true
	var gizli_var := false
	for k in app._plaza._katlar:
		var masa := 0
		for e in k["kisiler"]:
			if not e["kd"].get("done", false):
				masa += 1
		if masa > 4:
			en_fazla_ok = false
		if int(k.get("gizli", 0)) > 0:
			gizli_var = true
	_kontrol("plaza: katta en fazla 4 masa", en_fazla_ok)
	_not("plaza '+N' rozeti olan kat var", gizli_var)
	await _kaydet("plaza")

# ---------------------------------------------------------------- 2) detay kaydırma
func _en_cok_isci_oturum() -> Array:
	var en := ["", "", -1]
	for f in _veri_al().get("floors", []):
		for m in f["managers"]:
			var n := (m.get("workers", []) as Array).size()
			if n > int(en[2]):
				en = [String(m["id"]), String(f["key"]), n]
	return en

func _bolum_detay() -> void:
	print("== detay kaydirma")
	var en := _en_cok_isci_oturum()
	app.detay_ac(String(en[0]))
	await _bekle(0.6)
	await _kare(4)
	_kontrol("detay açıldı (%d işçili oturum)" % int(en[2]), app.gorunum == "detay")
	var kz: Kaydirici = app._detay.kay
	_not("detay icerik/gorunur/maks", [kz.icerik, kz.gorunur, kz.maks()])
	_kontrol("detay: kaydırılacak içerik var", kz.gerekli())
	_kontrol("detay: çubuk >= 10 px, tutamak >= 32 px", kz.bar.size.x >= 10.0 and kz.tutamak().size.y >= 32.0)
	# tutamağı sürükleyerek sona in
	app._input(_hareket(kz.tutamak().get_center()))
	app._input(_btn(kz.tutamak().get_center(), true))
	app._input(_hareket(Vector2(kz.bar.get_center().x, kz.bar.end.y + 30.0)))
	app._input(_btn(Vector2(kz.bar.get_center().x, kz.bar.end.y + 30.0), false))
	await _kare(3)
	_kontrol("detay: tutamağı sürükleyerek sonuna inildi", absf(kz.ofs - kz.maks()) < 0.5 and kz.maks() > 0.0)
	_kontrol("detay: sürükleme sonrası hâlâ detayda", app.gorunum == "detay")
	await _kare(2)
	# son işçi kartı görünür mü: içerik sonu = görünür alan sonu
	_kontrol("detay: sona inince içerik sonu görünür", kz.ofs + kz.gorunur >= kz.icerik - 0.5)
	# boşluğa tıkla -> bir sayfa
	kz.ofs = 0.0
	await _kare(2)
	var t := kz.tutamak()
	var p_bos := Vector2(kz.bar.get_center().x, minf(t.end.y + 40.0, kz.bar.end.y - 2.0))
	app._input(_btn(p_bos, true))
	app._input(_btn(p_bos, false))
	await _kare(2)
	_kontrol("detay: çubuk boşluğuna tıklama bir sayfa kaydırdı", absf(kz.ofs - minf(kz.gorunur, kz.maks())) < 0.5)
	# içeriği sol tuşla tutup sürükle
	kz.ofs = 0.0
	await _kare(2)
	app._input(_btn(Vector2(150, 420), true))
	app._input(_hareket(Vector2(150, 380)))
	app._input(_hareket(Vector2(150, 330)))
	app._input(_btn(Vector2(150, 330), false))
	await _kare(2)
	_not("detay surukleme ofs", [kz.ofs, kz.maks(), app.gorunum])
	_kontrol("detay: içerik sürükleme (en çok 90 px)", absf(kz.ofs - minf(90.0, kz.maks())) < 1.5)
	# 4 px eşik: küçük oynama kaydırmaz
	kz.ofs = 0.0
	app._input(_btn(Vector2(150, 420), true))
	app._input(_hareket(Vector2(150, 418)))
	app._input(_btn(Vector2(150, 418), false))
	_kontrol("detay: 4 px eşiği altı kaydırmaz", kz.ofs == 0.0)
	# v8: işçi satırına tıklama artık Kariyer kartını açar (bu tıklama bir satıra denk geldiyse detaya dön)
	await _bekle(0.5)
	if app.gorunum == "kariyer":
		app.esc()
		await _bekle(0.5)
	# klavye
	kz.ofs = 0.0
	app._input(_tus(KEY_DOWN))
	var d1 := kz.ofs
	app._input(_tus(KEY_PAGEDOWN))
	var d2 := kz.ofs
	app._input(_tus(KEY_UP))
	var d3 := kz.ofs
	app._input(_tus(KEY_PAGEUP))
	_kontrol("detay: ↓ ↑ PgDn PgUp tuşları", d1 > 0.0 and d2 > d1 and d3 < d2 and kz.ofs < d3)
	app._input(_tus(KEY_END))
	_kontrol("detay: End sona gider", absf(kz.ofs - kz.maks()) < 0.5)
	# tekerlek hâlâ çalışıyor
	kz.ofs = 0.0
	app._input(_btn(Vector2(150, 400), true, MOUSE_BUTTON_WHEEL_DOWN))
	_kontrol("detay: tekerlek çalışıyor", kz.ofs > 0.0)
	# görüntü: ortada, üstüne gelinmiş çubuk
	kz.ofs = kz.maks() * 0.45
	app._input(_hareket(kz.tutamak().get_center()))
	await _kare(2)
	await _kaydet("detay_cubuk")
	# oturum başlığı yerine güncel iş + rol etiketi
	var m: Dictionary = app._mudur_bul(String(en[0]))
	_kontrol("detay: güncel_is var ve markdown yok", String(m.get("guncel_is", "")) != "" and String(m["guncel_is"]).find("](") < 0)
	_not("detay guncel_is / title", [m.get("guncel_is", ""), m.get("title", "")])
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.45)
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.45)
	_kontrol("detay: Esc Esc plazaya döner", app.gorunum == "plaza")

# ---------------------------------------------------------------- 3) ofis listesi + arşiv
func _etkin_say(f: Dictionary) -> int:
	var n := 0
	for m in f["managers"]:
		if String(m["state"]) != "away":
			n += 1
	return n

func _bolum_ofis_liste() -> void:
	print("== ofis listesi")
	# sentetik kat: 9 etkin + 8 arşiv oturum (her iki veri kipinde de aynı)
	var d: Dictionary = _veri_al().duplicate(true)
	var sent := {"key": "Sentetik Kat", "name": "Sentetik Kat", "path": "C:/x", "last_active": 1.0, "lit": true, "managers": []}
	var now := float(d.get("now", Time.get_unix_time_from_system()))
	for i in 9:
		sent["managers"].append({"id": "s%d" % i, "title": "Etkin oturum %d" % i, "guncel_is": "Etkin iş numarası %d" % i, "state": "idle", "last_active": now - 100.0 - i, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "", "workers": []})
	for i in 8:
		sent["managers"].append({"id": "a%d" % i, "title": "Arşiv oturum %d" % i, "guncel_is": "Arşiv iş %d" % i, "state": "away", "last_active": now - 90000.0 - i, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "", "workers": []})
	d["floors"].append(sent)
	var ham := d.duplicate(true)
	app.veri_kaynagi = func() -> Dictionary: return ham.duplicate(true)
	app._tara()
	await _bekle(0.5)
	app.kat_ac("Sentetik Kat")
	await _bekle(0.6)
	await _kare(4)
	var o: Control = app._ofis
	var kz: Kaydirici = o.kay
	_kontrol("ofis: sentetik kat açıldı", app.gorunum == "ofis" and String(o.floor_d.get("name", "")) == "Sentetik Kat")
	_kontrol("ofis: 9 etkin oturum listede (3 sınırı yok)", o._satirlar.size() == 9)
	_kontrol("ofis: liste kaydırılabilir, çubuk >= 10, tutamak >= 32", kz.gerekli() and kz.bar.size.x >= 10.0 and kz.tutamak().size.y >= 32.0)
	# tekerlek, çubuk sürükleme, tuşlar
	app.fare_tekerlek(1)
	_kontrol("ofis: tekerlek", kz.ofs > 0.0)
	kz.ofs = 0.0
	app._input(_tus(KEY_PAGEDOWN))
	_kontrol("ofis: PgDn", kz.ofs > 0.0)
	app._input(_tus(KEY_END))
	_kontrol("ofis: End sonuna indi", absf(kz.ofs - kz.maks()) < 0.5)
	await _kare(3)
	# son oturum kartına ulaşılabiliyor mu
	var son: Dictionary = o._satirlar[o._satirlar.size() - 1]
	var h: Dictionary = o.hedef_at((son["r"] as Rect2).get_center())
	_kontrol("ofis: sondaki (9.) oturum kartına ulaşılıyor", String(h.get("mid", "")) == "s8" or String(h.get("mid", "")) == String(son["m"]["id"]))
	app._input(_hareket(kz.tutamak().get_center()))
	await _kare(2)
	await _kaydet("ofis_liste")
	# çubuğu sürükle
	kz.ofs = 0.0
	await _kare(2)
	var tc := kz.tutamak().get_center()
	app._input(_btn(tc, true))
	app._input(_hareket(Vector2(tc.x, tc.y + 40)))
	app._input(_btn(Vector2(tc.x, tc.y + 40), false))
	_kontrol("ofis: çubuk sürüklendi", kz.ofs > 0.0)
	# içerik sürükleme: sürüklenince tıklama sayılmaz, sürüklenmezse kart açılır
	kz.ofs = 0.0
	await _kare(2)
	var c0: Vector2 = (o._satirlar[1]["r"] as Rect2).get_center()
	app._input(_btn(c0, true))
	app._input(_hareket(c0 + Vector2(0, -60)))
	app._input(_btn(c0 + Vector2(0, -60), false))
	await _bekle(0.4)
	_kontrol("ofis: kart üstünden sürükleme kaydırır, detay AÇMAZ", app.gorunum == "ofis" and kz.ofs > 40.0)
	kz.ofs = 0.0
	await _kare(2)
	var c1: Vector2 = (o._satirlar[2]["r"] as Rect2).get_center()
	app._input(_btn(c1, true))
	app._input(_btn(c1, false))
	await _bekle(0.5)
	_kontrol("ofis: sürüklemeden tıklama kartı açar", app.gorunum == "detay" and String(app._mid) == "s2")
	app.geri()
	await _bekle(0.45)
	# kaydırma konumu kat anahtarına bağlı
	kz.ofs = 140.0
	await _kare(2)
	var ofs_x: float = kz.ofs
	var baska := ""
	for f in _veri_al().get("floors", []):
		if String(f["key"]) != "Sentetik Kat":
			baska = String(f["key"])
			break
	app.geri()
	await _bekle(0.45)
	app.kat_ac(baska)
	await _bekle(0.5)
	_kontrol("ofis: başka katta konum 0", is_zero_approx(o.kay.ofs))
	app.geri()
	await _bekle(0.45)
	app.kat_ac("Sentetik Kat")
	await _bekle(0.5)
	_kontrol("ofis: konum kat anahtarına bağlı (geri gelince korunur)", absf(o.kay.ofs - ofs_x) < 0.5)
	# arşiv: 8 oturum hepsi gezilebilir
	app._hedef_calistir({"tip": "arsiv"})
	await _kare(3)
	_kontrol("ofis: arşiv listesi 8 oturum", o._satirlar.size() == 8 and o.arsiv_acik_mi())
	_kontrol("ofis: arşiv kaydırılabilir", o.kay.gerekli())
	app._input(_tus(KEY_END))
	await _kare(2)
	var h2: Dictionary = o.hedef_at((o._satirlar[7]["r"] as Rect2).get_center())
	_kontrol("ofis: arşivde 8. oturuma ulaşılıyor", String(h2.get("mid", "")) == "a7")
	app._input(_tus(KEY_ESCAPE))
	await _kare(2)
	_kontrol("ofis: Esc arşivi kapatır", not o.arsiv_acik_mi() and app.gorunum == "ofis")
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.45)
	_kontrol("ofis: Esc plazaya döner", app.gorunum == "plaza")
	# eski veri kaynağına dön
	if ornek:
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	else:
		var ok := Okuyucu.new()
		app.veri_kaynagi = func() -> Dictionary: return ok.tara()
	app._tara()
	await _bekle(0.5)

# ---------------------------------------------------------------- 4) plaza kat kaydırma (8+ kat)
func _bolum_plaza_kaydirma() -> void:
	print("== plaza kaydirma")
	var d: Dictionary = _veri_al().duplicate(true)
	var now := float(d.get("now", Time.get_unix_time_from_system()))
	for i in 9:
		d["floors"].append({"key": "Kat%d" % i, "name": "Kat %d" % i, "path": "C:/k%d" % i, "last_active": 10.0 - i, "lit": false, "managers": [
			{"id": "k%d" % i, "title": "Kat işi %d" % i, "guncel_is": "İş %d" % i, "state": "idle", "last_active": now - 100.0 - i, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "", "workers": []}]})
	var ham := d.duplicate(true)
	app.veri_kaynagi = func() -> Dictionary: return ham.duplicate(true)
	app._tara()
	await _bekle(0.6)
	await _kare(3)
	var p: Control = app._plaza
	var kz: Kaydirici = p.kay
	_kontrol("plaza: 8+ katla çubuk görünür (%d kat)" % (ham["floors"] as Array).size(), kz.gerekli() and kz.bar.size.x >= 10.0 and kz.tutamak().size.y >= 32.0)
	var off0: int = p._off
	app._input(_tus(KEY_UP))
	await _kare(2)
	_kontrol("plaza: ↑ tuşu yukarı kat gösterir", p._off == off0 + 1)
	app._input(_tus(KEY_DOWN))
	await _kare(2)
	_kontrol("plaza: ↓ tuşu geri döner", p._off == off0)
	app._input(_tus(KEY_PAGEUP))
	await _kare(2)
	_kontrol("plaza: PgUp bir sayfa", p._off >= mini(off0 + 3, (ham["floors"] as Array).size() - 5))
	var ust: int = p._off
	# çubuk sürükleme
	var tc := kz.tutamak().get_center()
	app._input(_btn(tc, true))
	app._input(_hareket(Vector2(tc.x, kz.bar.end.y)))
	app._input(_btn(Vector2(tc.x, kz.bar.end.y), false))
	await _kare(3)
	_kontrol("plaza: çubuğu alta sürükleyince en alt katlar", p._off == 0)
	# boşluğa tıkla
	var t := kz.tutamak()
	app._input(_btn(Vector2(kz.bar.get_center().x, kz.bar.position.y + 10.0), true))
	app._input(_btn(Vector2(kz.bar.get_center().x, kz.bar.position.y + 10.0), false))
	await _kare(3)
	_kontrol("plaza: çubuk boşluğuna tıklama bir sayfa kaydırır", p._off > 0)
	# kat anahtarına bağlı konum: yeni bir kat listenin başına eklenince ekrandaki katlar kaymaz
	var alt_once: String = String(p._katlar[0]["key"])
	var d2 := ham.duplicate(true)
	(d2["floors"] as Array).insert(0, {"key": "Yeni Kat", "name": "Yeni Kat", "path": "C:/y", "last_active": 99.0, "lit": true, "managers": [
		{"id": "y1", "title": "Yeni", "guncel_is": "Yeni iş", "state": "working", "last_active": now, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "", "workers": []}]})
	ham = d2
	app._tara()
	await _bekle(0.6)
	await _kare(3)
	_kontrol("plaza: kaydırma konumu kat anahtarına bağlı (başa kat eklenince ekran sıçramaz)", String(p._katlar[0]["key"]) == alt_once)
	# katlara tıklama hâlâ doğru (kaydırılmış)
	var dogru := 0
	var say := 0
	for k in p._katlar:
		var pt := _kat_noktasi(k)
		if pt.x < 0:
			continue
		app.fare_bas(pt)
		app.fare_birak(pt)
		await _bekle(0.45)
		say += 1
		if app.gorunum == "ofis" and app._kat_key == String(k["key"]):
			dogru += 1
		app.geri()
		await _bekle(0.45)
	_kontrol("plaza: kaydırılmış katlarda bas+bırak tıklaması doğru kata gider (%d/%d)" % [dogru, say], say > 0 and dogru == say)
	# içerik sürükleme (bina üstünden) kat açmaz
	var k0: Dictionary = p._katlar[2]
	var pt0 := _kat_noktasi(k0)
	var o_once: int = p._off
	app._input(_btn(pt0, true))
	app._input(_hareket(pt0 + Vector2(0, 90)))
	app._input(_btn(pt0 + Vector2(0, 90), false))
	await _bekle(0.5)
	_kontrol("plaza: bina üstünden sürükleme kaydırır, kat AÇMAZ", app.gorunum == "plaza" and p._off != o_once)
	_not("ust", ust)
	if ornek:
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	else:
		var ok := Okuyucu.new()
		app.veri_kaynagi = func() -> Dictionary: return ok.tara()
	app._tara()
	await _bekle(0.6)

# ---------------------------------------------------------------- 5) geri dönüş yolları: görünümler
func _bolum_geri_yollar_gorunumler() -> void:
	print("== geri yollari (gorunumler)")
	var f0: Dictionary = (_veri_al()["floors"] as Array)[0]
	app.kat_ac(String(f0["key"]))
	await _bekle(0.5)
	# ofis: Geri düğmesi
	app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	_kontrol("B5 ofis: görünür Geri düğmesi plazaya döner", app.gorunum == "plaza")
	app.kat_ac(String(f0["key"]))
	await _bekle(0.5)
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.5)
	_kontrol("B5 ofis: Esc plazaya döner", app.gorunum == "plaza")
	app.kat_ac(String(f0["key"]))
	await _bekle(0.5)
	app.fare_tikla(Vector2(300, 100), MOUSE_BUTTON_RIGHT)
	var menu_geri := false
	for o in app._menu_ogeler:
		if String(o["eylem"]) == "geri":
			menu_geri = true
	_kontrol("B5 ofis: sağ tık menüsünde 'Geri' var", menu_geri)
	app._input(_tus(KEY_ESCAPE))
	_kontrol("B5 menü: Esc kapatır", not app._menu_acik)
	app.fare_tikla(Vector2(300, 100), MOUSE_BUTTON_RIGHT)
	app.fare_tikla(Vector2(5, 650), MOUSE_BUTTON_LEFT)
	_kontrol("B5 menü: dışarı tıklama kapatır", not app._menu_acik)
	app.geri()
	await _bekle(0.5)
	# detay
	var mid := String((f0["managers"] as Array)[0]["id"])
	app.detay_ac(mid)
	await _bekle(0.5)
	app.fare_tikla(app._geri_r.get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.5)
	var detay_geri_ok: bool = app.gorunum == "plaza" or app.gorunum == "ofis"
	_kontrol("B5 detay: Geri düğmesi bir üst görünüme döner", detay_geri_ok)
	if app.gorunum == "ofis":
		app.geri()
		await _bekle(0.5)
	app.detay_ac(mid)
	await _bekle(0.5)
	app._input(_tus(KEY_ESCAPE))
	await _bekle(0.5)
	_kontrol("B5 detay: Esc döner", app.gorunum != "detay")
	app.esc()
	await _bekle(0.5)
	if app.gorunum != "plaza":
		app.esc()
		await _bekle(0.5)
	# lejant
	app.lejant_ac()
	await _kare(2)
	app._input(_tus(KEY_ESCAPE))
	# K2 kesimi: lejant Esc/tıklama kapatma kontrolleri ekran_pano_puantaj.gd (B5 lejant) içinde, aynı plaza/fikstür durumunda
	app.lejant_ac()
	app.fare_tikla(Vector2(200, 300), MOUSE_BUTTON_LEFT)

# ---------------------------------------------------------------- 6) şerit
func _serit_resim(ad: String) -> void:
	await _kare(3)
	var s: Serit = app._serit
	if s != null and s.pencere != null:
		_kaydet_img(s.pencere.get_texture().get_image(), ad)

func _bolum_serit() -> void:
	print("== serit")
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	_kontrol("serit: 3B sahneler serbest", app._plaza == null and app._ofis == null and app._detay == null)
	_kontrol("serit: pencere %dx%d (48 px, iki satır)" % [Serit.TAM, Serit.YUK], s.pencere.size == Vector2i(Serit.TAM, Serit.YUK) and DisplayServer.window_get_size() == Vector2i(Serit.ALAN_W, Serit.YUK))
	_kontrol("serit: aktif iş var", s.isler.size() >= 1)
	var sirketler := {}
	for i in s.isler:
		sirketler[String(i["sirket"])] = int(i["n"])
	_not("serit sirket -> N", sirketler)
	# ▶ N o şirketin sayısı
	var n_dogru := true
	for i in s.isler:
		var say := 0
		for f in app._veri["floors"]:
			if String(f["name"]) == String(i["sirket"]):
				for m in f["managers"]:
					if String(m["state"]) in ["working", "delegating"]:
						say += 1
		if int(i["n"]) != say:
			n_dogru = false
	_kontrol("serit: '▶ N' o şirketin çalışan oturum sayısı", n_dogru)
	# metinlerde markdown / ham araç adı yok
	var temiz := true
	for i in s.isler:
		var tum := String(i["is"])
		for sat in i["satirlar"]:
			tum += " " + String(sat["m"])
		for yasak in ["](", "**", "`", "#local", "mcp__", "WebFetch", "SubagentHandback", "Bash", "Grep"]:
			if tum.find(yasak) >= 0:
				temiz = false
				print("  KALINTI: ", yasak, " -> ", tum)
	_kontrol("serit: markdown kalıntısı / ham araç adı yok", temiz)
	for i in s.isler:
		print("  SERIT ISI: [", i["sirket"], "] ", i["is"], " | ", (i["satirlar"] as Array).map(func(x): return x["m"]))
	await _serit_resim("serit_1_ham" if not ornek else "serit_1")
	if not ornek:
		var sirasi := 0
		for it in s.isler:
			s._odak_ata(it)
			await _bekle(1.0)
			var ad_ := "serit_gercek_%d" % sirasi
			var v78 := String(it["mid"]).begins_with("153414a7")
			if v78:
				ad_ = "serit_gercek_v78"
			await _serit_resim(ad_)
			if v78:
				print("  V78 SATIR1: ", it["is"])
				print("  V78 SATIR2: ", (it["satirlar"] as Array).map(func(x): return x["m"]))
				_kontrol("gercek vaka: 1. satır ham kullanıcı mesajı/markdown içermiyor", String(it["is"]).find("](") < 0 and String(it["is"]) != "")
				_kontrol("gercek vaka: 1. satır kesilmiyor ('…' yok)", String(it["is"]).find("…") < 0)
				if s._marq_gerek:
					await _bekle(3.2)
					await _serit_resim("serit_gercek_v78_kayma")
			sirasi += 1
		for i0 in s.isler:
			if String(i0["is"]).find("(C1") >= 0:
				print("  KALINTI SATIR: ", i0)
		_kontrol("gercek veri: şerit 1. satırlarında markdown ve ... kesmesi yok", not s.isler.any(func(i): return String(i["is"]).find("](") >= 0 or String(i["is"]).find("…") >= 0))
	# döngü: 2. satır 6 sn, oturum 12 sn
	var sat0: int = s._sat2
	var sat_sayisi := 0
	if not s.guncel_is().is_empty():
		sat_sayisi = (s.guncel_is()["satirlar"] as Array).size()
	s._t2 = 5.8
	s._t1 = 0.0
	await _bekle(0.6)
	_kontrol("serit: 2. satır 6 sn'de bir döner", sat_sayisi < 2 or s._sat2 != sat0)
	var mid0: String = s._odak_mid
	s._t1 = 11.7
	await _bekle(0.7)
	_kontrol("serit: 1. satırdaki oturum 12 sn'de bir değişir", s.isler.size() < 2 or s._odak_mid != mid0)
	# renk geçişi: şirket değişimi, ara kare
	var iki_sirket := false
	for a in s.isler:
		for b in s.isler:
			if String(a["sirket"]) != String(b["sirket"]):
				iki_sirket = true
	if iki_sirket:
		# önce ilk şirkette dur
		var bas: Dictionary = s.isler[0]
		s._odak_ata(bas)
		await _bekle(0.9)
		await _serit_resim("serit_1")
		var hedef: Dictionary = {}
		for a in s.isler:
			if String(a["sirket"]) != String(bas["sirket"]):
				hedef = a
				break
		s._odak_ata(hedef)
		await _bekle(0.25)
		var wipe_ara: float = s._wipe
		await _serit_resim("serit_gecis")
		_kontrol("serit: renk geçişi ara karede (silme %.2f, 0..1 arası)" % wipe_ara, wipe_ara > 0.05 and wipe_ara < 0.98)
		await _bekle(0.8)
		_kontrol("serit: geçiş 0,5 sn'de tamamlanır", s._wipe >= 1.0)
		await _serit_resim("serit_2")
		_kontrol("serit: iki şirket iki farklı renk", Yazi.sirket_renk(String(bas["sirket"])) != Yazi.sirket_renk(String(hedef["sirket"])))
	else:
		_not("serit", "tek sirket aktif: renk gecisi bu veri kipinde denenemedi")
	# kayan 1. satır: uzun adım KESİLMEZ, 30 px/sn kayar
	if ornek:
		var dm := _kopya()
		var mm := _mud(dm, "m1")
		mm["current_step"] = "v70 onayını kaydet, M3/M4 tasarımını oku ve şablon sistemini gözden geçirip işi altı parçaya böl"
		mm["surum"] = "v78"
		mm["guncel_is"] = "Uzun adım"
		_ver(dm)
		await _bekle(0.5)
		s._odak_ata(s.isler[0])
		await _bekle(2.6)
		await _serit_resim("serit_marquee_1")
		var o1: float = Serit.marquee_ofs(s._m_tasma, float(Time.get_ticks_msec() - s._m_t0) / 1000.0)
		_kontrol("serit: uzun 1. satır taşıyor ve kayıyor (taşma %.0f px, ofs %.0f)" % [s._m_tasma, o1], s._m_tasma > 0.0 and o1 > 0.0)
		await _bekle(1.5)
		await _serit_resim("serit_marquee_2")
		_kontrol("serit: 1. satırda '…' yok (kesilmez)", String(s.isler[0]["is"]).find("…") < 0 and String(s.isler[0]["is"]).begins_with("v78 · "))
		_ver(taban.duplicate(true))
		await _bekle(0.6)
	# olay: oturum hemen öne gelir, 2. satır olayı yazar
	if s.isler.size() > 0:
		var son_is: Dictionary = s.isler[s.isler.size() - 1]
		s._odak_ata(s.isler[0])
		await _bekle(0.6)
		s.olay({"tur": "isci_bitti", "ad": "Max", "kat": son_is["sirket"], "mid": son_is["mid"], "tip": "uygulayici", "sure": 840.0, "baslik": son_is["is"], "durum": "done"})
		await _bekle(0.5)
		_kontrol("serit: olayda ilgili oturum hemen öne geldi", s._odak_mid == String(son_is["mid"]) and s.olay_aktif())
		_kontrol("serit: 2. satır olayı yazıyor ('Max işini bitirdi · 14 dk')", s.satir2_metni() == "Max işini bitirdi · 14 dk")
		var odak_olay: String = s._odak_mid
		s._t1 = 11.9
		s._t2 = 5.9
		await _bekle(0.6)
		_kontrol("serit: olay sırasında döngü durur", s._odak_mid == odak_olay and s.olay_aktif())
		await _serit_resim("serit_olay")
		s._olay["bitis"] = Time.get_ticks_msec() + 200
		await _bekle(0.8)
		_kontrol("serit: olay 8 sn sonra biter (hızlandırılmış)", not s.olay_aktif())
	_kontrol("serit: OLAY_SN = 8", Serit.OLAY_SN == 8.0 and Serit.SATIR2_SN == 6.0 and Serit.SATIR1_SN == 12.0)
	# fare üstünde döngü durur
	s.fare_ustunde(true)
	var o_mid: String = s._odak_mid
	s._t1 = 11.9
	await _bekle(0.6)
	_kontrol("serit: fare tutamak üstündeyken döngü durur", s._odak_mid == o_mid)
	s.fare_ustunde(false)
	# bekleyen rozeti
	_kontrol("serit: bekleyen sayısı doğru", s.bekleyen == _bekleyen_say())
	# sakin hal: tek satır
	var bos := _kopya()
	for f in bos["floors"]:
		for m in f["managers"]:
			m["state"] = "idle"
			m["workers"] = []
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(bos)
	app.olay_gorsel.sifirla()   # v8b: bitti rozeti 60 sn kalır (şerit tam modda); sakin hali için sıfırla
	await _bekle(0.3)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
	await _bekle(0.8)
	_kontrol("serit sakin: tek satıra iner (yükseklik %d)" % s.yuk, s.yuk == Serit.YUK_SAKIN and s.genislik == Serit.SAKIN and s.pencere.size.y == Serit.YUK_SAKIN)
	await _serit_resim("serit_sakin")
	_ver(taban.duplicate(true))
	if not ornek:
		var ok := Okuyucu.new()
		app.veri_kaynagi = func() -> Dictionary: return ok.tara()
		app._tara()
	await _bekle(0.8)
	_kontrol("serit: iş gelince iki satıra döner", s.yuk == Serit.YUK or not ornek)
	# B5: şerit -> plaza ⌂ düğmesi + ikinci yol
	var plaza_btn := Vector2(55, s.yuk * 0.5)
	app._input(_btn(plaza_btn, true))
	await _bekle(0.9)
	_kontrol("B5 şerit: görünür '⌂ Plaza' düğmesi plazaya döner", app.mod == "plaza")
	app.mod_uygula("serit")
	await _bekle(1.0)
	app._tepsi.tikla(MOUSE_BUTTON_LEFT, Vector2i.ZERO)
	await _bekle(0.9)
	_kontrol("B5 şerit: tepsi simgesi sol tık plazaya döner", app.mod == "plaza")

func _bekleyen_say() -> int:
	var n := 0
	for f in app._veri["floors"]:
		for m in f["managers"]:
			if String(m["state"]) == "waiting":
				n += 1
	return n

# ---------------------------------------------------------------- 7) bildirim kartı
func _bolum_kart() -> void:
	print("== kart")
	if not ornek:
		_not("kart", "gercek veride deterministik olay yok; ornek veride denenir")
		return
	app.mod_uygula("serit")
	await _bekle(1.2)
	app._bildirim.kal_sn = 3.0
	app._bildirim.kuyruk.clear()
	for i in 30:
		if app._bildirim.pencere == null:
			break
		await _bekle(0.5)
	app._bildirim.kal_sn = 3.0
	var d := _kopya()
	var m1: Dictionary = _mud(d, "m1")
	m1["state"] = "waiting"
	if not m1.has("soru"):
		m1["soru"] = "Devam edeyim mi?"
	for ww0 in m1["workers"]:
		ww0["state"] = "done"
	m1["last_active"] = 1795599999.0
	m1["soru"] = "v76'ya geçeyim mi?"
	for ww0 in m1["workers"]:
		ww0["state"] = "done"
	m1["recap"] = "v75 bitti: boss doruk saldırısı eklendi. Ayrıntı."
	m1.erase("guncel_is")
	var k0: int = app._bildirim.kart_say
	_ver(d)
	await _bekle(1.0)
	_kontrol("kart: bekliyor kartı açıldı", app._bildirim.kart_say == k0 + 1 and app._bildirim.pencere != null)
	if app._bildirim.kart != null:
		var ic: Dictionary = Kart.icerik(app._bildirim.kart.olay)
		_not("kart icerik", ic)
		_kontrol("kart: 1. satır şirket adı", String(ic["ust"]) == "Fluff Frenzy")
		_kontrol("kart: 2. satır 'Seni bekliyor: <soru>'", String(ic["orta"]) == "Seni bekliyor: v76'ya geçeyim mi?")
		_kontrol("kart: 3. satır '<ad> bekliyor · az önce'", String(ic["alt"]).begins_with(String(app._mudur_bul("m1")["ad"]) + " bekliyor · "))   # v10.2: rol birincil ad
		_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_soru")
	# işçi bitti kartı (özet): 3. satır "Max işini bitirdi · 14 dk"
	var ic2 := Kart.icerik({"tur": "isci_bitti", "kat": "Fluff Frenzy", "ad": "Max", "tip": "uygulayici", "sure": 840.0, "desc": "Boss animasyonlarını yap", "zaman": 0.0})
	_kontrol("kart: işçi bitti 3. satır", String(ic2["alt"]) == "Max işini bitirdi · 14 dk" and String(ic2["orta"]) == "Boss animasyonlarını yap")
	await _bekle(2.6)
	app.mod_uygula("plaza")
	await _bekle(0.8)

# ---------------------------------------------------------------- 8) bildirim / şerit modundan geri dönüş yolları (sıcak köşe, tepsi, kart ⌂)
func _bolum_geri_yol_modlar() -> void:
	print("== geri yol (bildirim modu)")
	var gy: GeriYol = app._geri_yol
	var k0 := gy.kart_say
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	_kontrol("bildirim: moda girerken onay kartı (6 sn)", gy.kart_say == k0 + 1 and gy.kart_pencere != null)
	var kart_resim: Image = gy.kart_pencere.get_texture().get_image() if gy.kart_pencere != null else null
	# sıcak köşe: sahte fare konumu
	var kose := gy.kose_nokta()
	gy.sahte_konum = Vector2i(10, 10)
	await _bekle(0.8)
	_kontrol("sicak kose: ortada fare hap göstermez", gy.hap_pencere == null)
	var h0 := gy.hap_say
	gy.sahte_konum = kose - Vector2i(3, 3)
	await _bekle(0.35)
	_kontrol("sicak kose: 0,6 sn dolmadan hap yok", gy.hap_pencere == null)
	await _bekle(1.0)
	_kontrol("sicak kose: köşede 0,6 sn kalınca hap göründü", gy.hap_pencere != null and gy.hap_say == h0 + 1)
	if gy.hap_pencere != null:
		var hap_resim := gy.hap_pencere.get_texture().get_image()
		var sayfa := Image.create(420, 140, false, Image.FORMAT_RGBA8)
		sayfa.fill(Color("20243a"))
		if kart_resim != null:
			sayfa.blend_rect(kart_resim, Rect2i(Vector2i.ZERO, kart_resim.get_size()), Vector2i(20, 10))
		sayfa.blend_rect(hap_resim, Rect2i(Vector2i.ZERO, hap_resim.get_size()), Vector2i(110, 98))
		sayfa.save_png(_yol("sicak_kose"))
		print("kaydedildi: sicak_kose")
		# hap tıklanır
		(gy.hap_pencere.get_child(0) as GeriYol.HapDugme).tikla()
		await _bekle(0.9)
		_kontrol("sicak kose: hap tıklanınca plaza modu", app.mod == "plaza")
	else:
		_kontrol("sicak kose: hap tıklanınca plaza modu", false)
	gy.sahte_konum = Vector2i(-1, -1)
	# yakın ama uzak köşe: 6 px dışında hap çıkmaz
	app.mod_uygula("bildirim")
	await _bekle(0.8)
	var h1 := gy.hap_say
	gy.sahte_konum = kose - Vector2i(40, 40)
	await _bekle(1.5)
	_kontrol("sicak kose: 6 px'ten uzakta hap çıkmaz", gy.hap_say == h1)
	# şerit modunda da çalışır
	app.mod_uygula("serit")
	await _bekle(1.0)
	gy.sahte_konum = kose
	await _bekle(1.4)
	_kontrol("sicak kose: şerit modunda da çalışır", gy.hap_pencere != null)
	gy.hap_kapat()
	gy.sahte_konum = Vector2i(-1, -1)
	# plaza modunda yoklama durur
	app.mod_uygula("plaza")
	await _bekle(0.8)
	var h2 := gy.hap_say
	gy.sahte_konum = kose
	await _bekle(1.4)
	_kontrol("sicak kose: plaza modunda yoklama durur", gy.hap_say == h2 and gy._zaman.is_stopped())
	gy.sahte_konum = Vector2i(-1, -1)
	# açılışta bildirim modu: ilk 5 sn hap kendiliğinden
	var h3 := gy.hap_say
	app.mod_uygula("bildirim", true)
	await _bekle(0.8)
	_kontrol("açılış bildirim modunda: hap kendiliğinden görünür", gy.hap_say == h3 + 1 and gy.hap_pencere != null)
	await _bekle(5.0)
	_kontrol("açılış hapı 5 sn sonra kapanır", gy.hap_pencere == null)
	# tepsi: sol tık plaza, sağ tık menü
	app._tepsi.tikla(MOUSE_BUTTON_RIGHT, Vector2i(100, 100))
	await _kare(3)
	_kontrol("tepsi: sağ tık menü açar, mod değişmez", app._tepsi.menu.visible and app.mod == "bildirim")
	app._tepsi.menu.hide()
	app._tepsi.tikla(MOUSE_BUTTON_LEFT, Vector2i(100, 100))
	await _bekle(0.9)
	_kontrol("B5 bildirim: tepsi sol tık plazaya döner", app.mod == "plaza")
	# bildirim modu: kart ⌂ düğmesi (kart görünürken)
	app.mod_uygula("bildirim")
	await _bekle(0.8)
	app._bildirim.kal_sn = 3.0
	_ver(_kopya())
	await _bekle(0.7)
	var d := _kopya()
	var m1 := _mud(d, "m1")
	if not m1.is_empty():
		m1["state"] = "waiting"
		if not m1.has("soru"):
			m1["soru"] = "Devam edeyim mi?"
		for ww0 in m1["workers"]:
			ww0["state"] = "done"
		m1["last_active"] = 1795599998.0
		_ver(d)
		await _bekle(1.2)
		_kontrol("B5 bildirim: kart ⌂ düğmesi var (kart görünürken)", app._bildirim.dugme_pencere != null)
		if app._bildirim.dugme_pencere != null:
			(app._bildirim.dugme_pencere.get_child(0) as KartDugme).tikla()
			await _bekle(0.9)
			_kontrol("B5 bildirim: kart ⌂ düğmesi plazaya döner", app.mod == "plaza")
	if app.mod != "plaza":
		app.mod_uygula("plaza")
		await _bekle(0.8)
	_ver(taban.duplicate(true)) if ornek else app._tara()

# ---------------------------------------------------------------- 9) metin taraması (markdown, ham araç adı, oturum kimliği)
func _bolum_metin_tarama() -> void:
	print("== metin taramasi")
	var rx := RegEx.new()
	rx.compile("[0-9a-f]{8}-[0-9a-f]{4}-")
	var yasak := ["](", "**", "`", "#local", "mcp__", "WebFetch", "SubagentHandback", "WebSearch", "update_plan"]
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app.mod_uygula("plaza")
	await _bekle(0.8)
	if app.gorunum != "plaza":
		app.esc()
		await _bekle(0.5)
	var floors: Array = _veri_al()["floors"]
	for r in 3:
		app._plaza._ovr.queue_redraw()
		await _kare(3)
	var f0: Dictionary = floors[0]
	app.kat_ac(String(f0["key"]))
	await _bekle(0.6)
	app._ofis._ovr.queue_redraw()
	await _kare(3)
	var m0: Dictionary = (f0["managers"] as Array)[0]
	app.detay_ac(String(m0["id"]))
	await _bekle(0.6)
	await _kare(3)
	app.geri()
	await _bekle(0.5)
	app.geri()
	await _bekle(0.5)
	# hover kartları
	for k in app._plaza._katlar:
		for e in k["kisiler"]:
			app.fare_hareket((e["rect"] as Rect2).get_center())
			await _kare(2)
		app.fare_hareket(_kat_noktasi(k))
		await _kare(2)
	Yazi.kayit_acik = false
	var sorun := 0
	var gorulen := {}
	for k in Yazi.kayit:
		var m := String(k["m"])
		gorulen[m] = true
		for y in yasak:
			if m.find(y) >= 0:
				sorun += 1
				print("  YASAK '", y, "' : ", m)
		if rx.search(m) != null:
			sorun += 1
			print("  OTURUM KIMLIGI: ", m)
	_kontrol("metinler: %d farklı metinde markdown/araç adı/kimlik yok" % gorulen.size(), sorun == 0 and gorulen.size() > 10)
	# kontrast + boyut (Yazi.kayit): ≥ 11 px
	var kucuk := 0
	for k in Yazi.kayit:
		if int(k["px"]) < 11:
			kucuk += 1
	_kontrol("metinler: yazı >= 11 px", kucuk == 0)
	# eski varsayılan Türkçe isimler görünmüyor
	var eski_isim := 0
	for m in gorulen:
		for e in Isimler.ESKI:
			if e != "Geronimo" and String(m).find(e) >= 0:
				eski_isim += 1
	_kontrol("metinler: eski Türkçe varsayılan isimler yok", eski_isim == 0)
	Yazi.kayit.clear()

# ---------------------------------------------------------------- 10) isim değiştirme kutusu: iki çıkış
func _bolum_isim_degistir() -> void:
	print("== isim kutusu")
	app.mod_uygula("plaza")
	await _bekle(0.8)
	var f0: Dictionary = (_veri_al()["floors"] as Array)[0]
	var mid := String((f0["managers"] as Array)[0]["id"])
	app.isim_degistir_ac(mid)
	await _kare(3)
	_kontrol("isim kutusu açıldı", app._isim_w != null)
	if app._isim_w != null:
		app._isim_w.window_input.emit(_tus(KEY_ESCAPE))
		await _kare(3)
		_kontrol("B5 isim kutusu: Esc kapatır", app._isim_w == null)
	app.isim_degistir_ac(mid)
	await _kare(3)
	app.isim_kapat()
	_kontrol("B5 isim kutusu: Vazgeç/kapat kapatır", app._isim_w == null)

func _marquee_birim() -> void:
	_kontrol("marquee: başta 1,5 sn bekler", Serit.marquee_ofs(150.0, 1.0) == 0.0)
	_kontrol("marquee: 30 px/sn", absf(Serit.marquee_ofs(150.0, 3.5) - 60.0) < 0.01)
	_kontrol("marquee: sonda 1,5 sn bekler (taşma 90: 3 sn kayma, 1,5+3 sonra sabit)", Serit.marquee_ofs(90.0, 5.0) == 90.0)
	_kontrol("marquee: sonra başa döner", Serit.marquee_ofs(90.0, 1.5 + 3.0 + 1.5 + 0.2) == 0.0)
