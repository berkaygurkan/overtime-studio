extends SceneTree
## Overtime v9.2 testi: arka duvar logosu (8-bit), şirket maketi (ek zemin, tema seçimi), ofis ziyareti, çakışma/ayak izi denetimi.
## YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v92.gd -Zaman 300
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/ekran_goruntusu_v92.gd -Zaman 300
## -Ornek 1: fikstür verisi; tüm temalar + ziyaret + seviye kontrolleri, shots/v92o_*.png.  -Ornek 0: önce aynı kontroller (fikstürle), sonra GERÇEK veri
## katlarının ofis görünümü (logo + maket) shots/v92_*.png. Maketler (B işçisi) varsa gerçek dosya, yoksa kutu yer tutucu kullanılır (bilgi satırında yazar).

const T0 := 1000000
var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var _on := "v92_"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s.png" % [_on, ad])

func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _kaydet(ad: String) -> void:
	await _kare(3)
	_kaydet_img(root.get_viewport().get_texture().get_image(), ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

## Fikstür: Pip + diğer işçiler çalışsın (ziyaret edebilecek işçi olsun).
func _calisan_veri() -> Dictionary:
	var d := taban.duplicate(true)
	for f in d["floors"]:
		for m in f["managers"]:
			for w in m["workers"]:
				if String(w["type"]) in ["tarayici", "kidemli", "asset-ustasi", "test-kosucu", "uygulayici"]:
					w["state"] = "working"
	return d

func _ofis_ac(key: String) -> void:
	if app.gorunum != "plaza":
		app.geri()
		await _gecis_bekle()
	app.kat_ac(key)
	await _gecis_bekle()
	await _bekle(0.3)

func _ofis() -> Control:
	return app._ofis

## Dünya noktasının ekran (sahne) koordinatı.
func _ekran(p: Vector3) -> Vector2:
	return _ofis()._ap(p)

func _ekran_kutu(c: Vector3, yaricap: Vector2, yukseklik: float) -> Rect2:
	var r := Rect2(_ekran(Vector3(c.x - yaricap.x, 0, c.z - yaricap.y)), Vector2.ZERO)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for y in [0.0, yukseklik]:
				r = r.expand(_ekran(Vector3(c.x + sx * yaricap.x, y, c.z + sz * yaricap.y)))
	return r

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	_on = "v92o_" if ornek else "v92_"
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app._olaylar.dogrulama_sn = 0.0
	app.bosverilen = {}
	app.test_plaza_ekranda = true
	app._bildirim.kal_sn = 0.8
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.saat_degistir(13.5)
	_ver(_calisan_veri())
	await _bekle(2.5)
	app._bildirim.kuyruk.clear()
	var mk_gercek := ResourceLoader.exists("res://scripts/maketler.gd")
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " Maketler dosyası: ", "VAR" if mk_gercek else "yok (yer tutucu)")
	await _bolum_logo_maket_katlar()
	await _bolum_temalar()
	await _bolum_ziyaret()
	await _bolum_seviye()
	await _bolum_performans()
	if not ornek:
		await _bolum_gercek()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- 1) fikstür katları: logo + maket + sınırlar
func _kat_kontrolleri(etiket: String, kat: Dictionary, ek := "") -> void:
	var o = _ofis()
	var b: Dictionary = o.maket_bilgi()
	var ad := String(kat.get("name", ""))
	var beklenen := MaketTema.sec(ad, String(kat.get("path", "")))
	_kontrol("[%s] tema beklenen (%s)" % [etiket, beklenen], String(b["tema"]) == beklenen)
	_kontrol("[%s] maket düğümü kurulu, ayak izi <= 1.8x1.3" % etiket, o.maket_kok != null and (b["boyut"] as Vector2).x <= 1.801 and (b["boyut"] as Vector2).y <= 1.301)
	# ekran sınırları: maket + ek zemin sahne alanının (420 x 372) içinde
	var bo: Vector2 = b["boyut"]
	var mr := _ekran_kutu(b["pos"], bo / 2.0, 1.3)
	var alan := Rect2(0, 0, 420, 372)
	_kontrol("[%s] maket ekran içinde (%s)" % [etiket, str(mr)], alan.encloses(mr))
	var ez: Rect2 = b["ek_zemin"]
	var kose := [Vector3(ez.position.x, 0, ez.end.y), Vector3(ez.end.x, 0, ez.end.y), Vector3(ez.position.x, 0, ez.position.y), Vector3(ez.end.x, 0, ez.position.y)]
	var zr := Rect2(_ekran(kose[0]), Vector2.ZERO)
	for q in kose:
		zr = zr.expand(_ekran(q))
	_kontrol("[%s] ek zemin ekran içinde (%s)" % [etiket, str(zr.grow(6.0))], alan.encloses(zr.grow(6.0)))
	# ayak izi masa/bar/kanepe kutularıyla kesişmez
	var kesisen := ""
	var mrect := Rect2(b["pos"].x - bo.x / 2.0, b["pos"].z - bo.y / 2.0, bo.x, bo.y)
	for en in b["engeller"]:
		if String(en["ad"]) != "maket" and (en["r"] as Rect2).intersects(mrect):
			kesisen = String(en["ad"])
	_kontrol("[%s] maket ayak izi masa/bar/kanepe/bitki kutularıyla çakışmıyor %s" % [etiket, kesisen], kesisen == "")
	# noktalar: ayak izinin içinde değil, kutularda değil, ek zemin içinde
	var kotu_nokta := 0
	for n in b["noktalar"]:
		var p: Vector3 = n["pos"]
		var v2 := Vector2(p.x, p.z)
		if mrect.has_point(v2) or not ez.grow(0.01).has_point(v2):
			kotu_nokta += 1
		for en in b["engeller"]:
			if (en["r"] as Rect2).has_point(v2):
				kotu_nokta += 1
	_kontrol("[%s] çalışma noktaları (%d) maket/masa içinde değil, ek zeminde" % [etiket, (b["noktalar"] as Array).size()], kotu_nokta == 0 and (b["noktalar"] as Array).size() >= 3)
	# logo
	var lg: Dictionary = b["logo"]
	var lr: Rect2 = lg.get("rect", Rect2())
	_kontrol("[%s] logo var (%s%s) ve sahne içinde" % [etiket, lg.get("tur", "?"), (" · " + String(lg.get("kaynak", ""))) if String(lg.get("kaynak", "")) != "" else ""], lr.size.x > 0 and alan.encloses(lr))
	o._ovr.queue_redraw()
	await _kare(3)
	var pl: Rect2 = o._plaka_rect
	_kontrol("[%s] logo şirket adı plakasıyla çakışmıyor (logo %s, plaka %s)" % [etiket, str(lr), str(pl)], not lr.intersects(pl))
	# logo kişilerle (baş/gövde) çakışmıyor
	var cakisan := 0
	for e in o._kisiler:
		var kr: Rect2 = e["rect"]
		if kr.intersects(lr):
			cakisan += 1
	_kontrol("[%s] logo hiçbir kişinin üstüne binmiyor (%d çakışma)" % [etiket, cakisan], cakisan == 0)
	var ml := _ekran_kutu(b["pos"], bo / 2.0, 1.3)
	_kontrol("[%s] logo maketle çakışmıyor" % etiket, not lr.intersects(ml))
	# logo dokusu: 32x32, renk <= 12
	var r: Dictionary = Logo.sirket_logo(String(kat.get("name", "")), String(kat["klasor"]) if kat.has("klasor") else String(kat.get("path", "")), Yazi.sirket_renk(String(kat.get("name", ""))))
	var img: Image = r["img"]
	var renk := {}
	for yy in img.get_height():
		for xx in img.get_width():
			var c := img.get_pixel(xx, yy)
			if c.a > 0.5:
				renk[c.to_html(false)] = true
	_kontrol("[%s] logo dokusu 32x32 ve <= 12 renk (%d)" % [etiket, renk.size()], img.get_width() == 32 and img.get_height() == 32 and renk.size() <= 12)

func _bolum_logo_maket_katlar() -> void:
	print("== fikstür katları: logo + maket")
	for f in (app._veri["floors"] as Array):
		await _ofis_ac(String(f["key"]))
		await _kat_kontrolleri("fikstür " + String(f["name"]), app._ofis.floor_d)
		await _kaydet("ofis_" + String(f["name"]).replace(" ", "_").replace("ğ", "g").replace("ç", "c"))
	await _ofis_ac(String(app._veri["floors"][0]["key"]))

# ---------------------------------------------------------------- 2) tüm temalar
func _bolum_temalar() -> void:
	print("== temalar (maket_zorla)")
	var f0: Dictionary = app._ofis.floor_d
	for t in MaketTema.TEMALAR:
		app.maket_zorla(t)
		await _bekle(0.25)
		await _kat_kontrolleri("tema " + t, app._ofis.floor_d)
		_kontrol("[tema %s] zorlanan tema uygulandı" % t, String(app._ofis.maket_bilgi()["tema"]) == t)
		await _kaydet("tema_" + t)
	# 1 / 2 / 3 işçili düzenler için de sınır denetimi (müdür sayısı = ada sayısı)
	app.maket_zorla("bilardo")
	for kat_adi in ["Fluff Frenzy"]:
		var d := _calisan_veri()
		for f in d["floors"]:
			if String(f["name"]) == kat_adi:
				var m3 = (f["managers"][0] as Dictionary).duplicate(true)
				m3["id"] = "m5"
				var m4 = (f["managers"][0] as Dictionary).duplicate(true)
				m4["id"] = "m6"
				f["managers"].append(m3)
				f["managers"].append(m4)
		_ver(d)
		await _bekle(0.8)
		await _ofis_ac(String(d["floors"][0]["key"]))
		await _kat_kontrolleri("3 ada (Fluff)", app._ofis.floor_d)
		await _kaydet("uc_ada")
		_ver(_calisan_veri())
		await _bekle(0.5)
	app.maket_zorla("")

# ---------------------------------------------------------------- 3) ziyaret
func _bolum_ziyaret() -> void:
	print("== ziyaret")
	await _ofis_ac(String(app._veri["floors"][0]["key"]))
	var o = _ofis()
	o.animasyon = false   # adımları elle ilerlet (deterministik)
	app.yogunluk_zorla("normal", false, 5)
	await _bekle(0.5)
	o.animasyon = false
	_kontrol("ziyaret: ofiste en az 2 çalışan işçi", _calisan_isci_say() >= 2)
	var maketlerden_gercek: bool = o.maket_gercek_mi()
	_not("Maketler gerçek dosya mı", maketlerden_gercek)
	# 1) gerçek aralıklar: 90 sn simülasyonda >= 1 ziyaret, aynı anda <= 2, ihlal yok
	o.ziyaret_hizli = false
	o.ihlaller.clear()
	var s0: int = o.ziyaret_sayac
	o.ziyaret_en_cok = 0
	o.maket_tik(450)
	_kontrol("ziyaret (normal): 90 sn'de >= 1 ziyaret başladı (%d)" % (o.ziyaret_sayac - s0), o.ziyaret_sayac - s0 >= 1)
	_kontrol("ziyaret: aynı anda en çok %d kişi (<= 2)" % o.ziyaret_en_cok, o.ziyaret_en_cok <= 2)
	_kontrol("ziyaret: kutu/çakışma ihlali yok (%d)" % o.ihlaller.size(), o.ihlaller.is_empty())
	# 2) hızlı mod: ekran görüntüsü + süre denetimi
	o.ziyaret_hizli = true
	for e in o._ist:
		if bool(e.get("isci", false)):
			e["zy_t"] = 0.4
	o.ihlaller.clear()
	var s1: int = o.ziyaret_sayac
	var kal_goruldu := false
	var yuruyen_goruldu := false
	var en_cok := 0
	var kal_suresi: Array = []   # her ziyaretçinin "kal" faz süresi (tık)
	var kal_say := {}
	var kesik := {}   # işçisi işini bitirip erken dönen ziyaretler
	for v0 in o._ziyaret:   # ölçüm başlamadan önce başlamış ziyaretlerin süresi baştan kesik
		kesik[int(v0["id"])] = true
	var cekildi := false
	var cekildi2 := false
	var sure_ihlal := 0
	for i in 900:
		o.maket_tik(1)
		en_cok = maxi(en_cok, (o._ziyaret as Array).size())
		for v in o._ziyaret:
			var id := int(v["id"])
			if bool(v.get("kesildi", false)):
				kesik[id] = true
			if String(v["faz"]) == "kal":
				kal_goruldu = true
				kal_say[id] = int(kal_say.get(id, 0)) + 1
			elif String(v["faz"]) == "git":
				yuruyen_goruldu = true
		if not cekildi and kal_goruldu:
			await _kaydet("ziyaret_maket_basinda")
			cekildi = true
		if not cekildi2 and yuruyen_goruldu and i > 6 and not (o._ziyaret as Array).is_empty() and String((o._ziyaret[0] as Dictionary)["faz"]) == "git":
			await _kaydet("ziyaret_yuruyor")
			cekildi2 = true
		if i % 30 == 0:
			await _kare(1)
	var bitmemis := {}   # döngü sonunda hâlâ maket başında olanların süresi yarım kalır; sayılmaz
	for v in o._ziyaret:
		if String(v["faz"]) == "kal":
			bitmemis[int(v["id"])] = true
	for id in kal_say:
		if bitmemis.has(id) or kesik.has(id):
			continue
		var sn: float = float(kal_say[id]) * 0.2
		if sn < 3.9 or sn > 8.3:
			sure_ihlal += 1
		kal_suresi.append(sn)
	_not("kalış süreleri (sn)", kal_suresi)
	_kontrol("ziyaret (hızlı): ziyaretçi yürüdü ve maketin başında durdu", yuruyen_goruldu and kal_goruldu)
	_kontrol("ziyaret: ekran görüntüsü alındı (maket başında + yürürken)", cekildi and cekildi2)
	_kontrol("ziyaret: kalış 4-8 sn (%d aykırı)" % sure_ihlal, sure_ihlal == 0 and kal_suresi.size() >= 1)
	_kontrol("ziyaret (hızlı): >= 3 ziyaret (%d), aynı anda <= 2 (%d)" % [o.ziyaret_sayac - s1, en_cok], o.ziyaret_sayac - s1 >= 3 and en_cok <= 2)
	_kontrol("ziyaret (hızlı): kişi konumları hiçbir masa/bar/kanepe/bitki/maket kutusunda değil, kişiler çakışmıyor (%d ihlal)" % o.ihlaller.size(), o.ihlaller.is_empty())
	if not o.ihlaller.is_empty():
		_not("ihlal örnekleri", o.ihlaller.slice(0, 5))
	# 3) bitince masaya dönüş: ziyaretçileri bitir, hepsi kendi masasında (ebeveyn + konum)
	var seviye0: String = o.seviye
	o.seviye = "sakin"   # yeni ziyaret başlamasın; mevcutlar eve dönsün
	for i in 400:
		o.maket_tik(1)
		if (o._ziyaret as Array).is_empty():
			break
	_kontrol("ziyaret: hepsi masasına döndü", (o._ziyaret as Array).is_empty())
	o.seviye = seviye0
	var yerinde := true
	for e in o._ist:
		if bool(e.get("isci", false)):
			var k: Node3D = e["k"]
			if k.get_parent() != e["g"] or k.position.distance_to(Vector3(0, 0, -0.36)) > 0.01 or String(k.get_meta("poz")) != "otur_yaz" and not bool(e.get("stale", false)):
				yerinde = false
	_kontrol("ziyaret: işçiler masada otur_yaz pozunda, ebeveyn + konum korunmuş", yerinde)
	# 4) çalışan olmayan işçi ziyaret etmez: tüm işçiler idle
	var d := _calisan_veri()
	for f in d["floors"]:
		for m in f["managers"]:
			for w in m["workers"]:
				w["state"] = "done"
	_ver(d)
	await _bekle(0.8)
	o = _ofis()
	o.animasyon = false
	var s2: int = o.ziyaret_sayac
	o.ziyaret_hizli = true
	o.maket_tik(200)
	_kontrol("ziyaret: çalışan işçi yoksa ziyaret yok (%d)" % (o.ziyaret_sayac - s2), o.ziyaret_sayac == s2)
	_ver(_calisan_veri())
	await _bekle(0.8)
	o = _ofis()
	o.ziyaret_hizli = false
	o.animasyon = true

func _calisan_isci_say() -> int:
	var n := 0
	for e in _ofis()._ist:
		if bool(e.get("isci", false)) and _ofis()._calisan_mi(e):
			n += 1
	return n

# ---------------------------------------------------------------- 4) yoğunluk seviyeleri
func _bolum_seviye() -> void:
	print("== yoğunluk ve ziyaret")
	var o = _ofis()
	o.animasyon = false
	var ort := {}
	for sv in ["sakin", "normal", "yogun", "haldir"]:
		app.yogunluk_zorla(sv, false, 5)
		await _bekle(0.5)
		o = _ofis()
		o.animasyon = false
		o.ziyaret_hizli = false
		var top := 0.0
		var en_az := 1.0e12
		var en_cok := 0.0
		for i in 300:
			var a: float = o._zy_aralik()
			top += a
			en_az = minf(en_az, a)
			en_cok = maxf(en_cok, a)
		ort[sv] = top / 300.0
		_not("aralık " + sv, "ort %.1f min %.1f maks %.1f" % [top / 300.0, en_az, en_cok])
		match sv:
			"sakin": _kontrol("sakin: kimse gitmez (aralık sonsuz)", en_az > 1.0e8)
			"normal": _kontrol("normal: aralık 20-40 sn", en_az >= 19.99 and en_cok <= 40.01)
			"yogun": _kontrol("yoğun: aralık 13,3-26,7 sn (1,5x)", en_az >= 13.3 and en_cok <= 26.7)
			"haldir": _kontrol("haldır: aralık 10-20 sn (2x)", en_az >= 9.99 and en_cok <= 20.01)
		# sakin: 120 sn'de ziyaret yok; diğerleri: >= 1
		var s0: int = o.ziyaret_sayac
		o.ihlaller.clear()
		o.ziyaret_en_cok = 0
		o.maket_tik(600)
		if sv == "sakin":
			_kontrol("sakin: 120 sn'de ziyaret yok (%d)" % (o.ziyaret_sayac - s0), o.ziyaret_sayac == s0)
		else:
			_kontrol("%s: 120 sn'de >= 1 ziyaret (%d)" % [sv, o.ziyaret_sayac - s0], o.ziyaret_sayac - s0 >= 1)
		_kontrol("%s: aynı anda <= 2, ihlal yok" % sv, o.ziyaret_en_cok <= 2 and o.ihlaller.is_empty())
		await _kaydet("seviye_" + sv)
	_kontrol("yoğunluk sırası: sakin > normal > yoğun > haldır (ortalama aralık)", float(ort["normal"]) > float(ort["yogun"]) and float(ort["yogun"]) > float(ort["haldir"]))
	app.yogunluk_zorla("", false, 5)
	await _bekle(0.4)
	_ofis().animasyon = true

# ---------------------------------------------------------------- 5) performans (5 fps adımı maliyeti)
func _bolum_performans() -> void:
	print("== performans")
	var o = _ofis()
	o.animasyon = false
	app.yogunluk_zorla("normal", false, 5)
	await _bekle(0.5)
	o = _ofis()
	o.animasyon = false
	var d := _tik_olc(o, 150)
	o.maket_acik = false
	o._kur_sahne()
	var d0 := _tik_olc(o, 150)
	o.maket_acik = true
	o._kur_sahne()
	_not("ilerle() ortalama µs: maketli %.0f · maketsiz %.0f" % [d, d0], d)
	_kontrol("performans: maket süsü + ziyaret mantığı tık başına < 1,5 ms (%.0f µs)" % d, d < 1500.0)
	var t0 := Time.get_ticks_usec()
	for i in 5:
		o._kur_sahne()
	_not("sahne kurma ms (maketli)", float(Time.get_ticks_usec() - t0) / 5000.0)
	o.animasyon = true

func _tik_olc(o: Control, adet: int) -> float:
	var t0 := Time.get_ticks_usec()
	for i in adet:
		o._maket_tik(o._n + i + 1000)
	return float(Time.get_ticks_usec() - t0) / float(adet)

# ---------------------------------------------------------------- 6) gerçek veri
func _bolum_gercek() -> void:
	print("== gerçek veri katları")
	var ok := Okuyucu.new()
	app.veri_kaynagi = func() -> Dictionary: return ok.tara()
	app.maket_zorla("")
	if app.gorunum != "plaza":
		app.geri()
		await _gecis_bekle()
	app._tara()
	await _bekle(2.0)
	var katlar: Array = app._veri.get("floors", [])
	_kontrol("gerçek veri: %d kat okundu" % katlar.size(), katlar.size() >= 1)
	print("%-18s | %-9s | %-9s | %s" % ["şirket", "maket", "logo", "logo kaynağı"])
	for f in katlar:
		await _ofis_ac(String(f["key"]))
		var o = _ofis()
		var b: Dictionary = o.maket_bilgi()
		var lg: Dictionary = b["logo"]
		print("%-18s | %-9s | %-9s | %s" % [f["name"], b["tema"], lg.get("tur", ""), lg.get("kaynak", "")])
		await _kat_kontrolleri("gerçek " + String(f["name"]), o.floor_d)
		await _kaydet("ofis_" + String(f["name"]).replace(" ", "_").replace("ğ", "g").replace("ç", "c").replace("&", "ve"))
	app.geri()
	await _gecis_bekle()
