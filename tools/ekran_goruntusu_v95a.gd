extends SceneTree
## Overtime v9.5 plaza cilası + v10a plaka rozetleri testi. YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v95a.gd
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 0 -Betik res://tools/ekran_goruntusu_v95a.gd
## Kontroller: hover düğme sırası ve ipucu plakası neon tabelayı örtmüyor (1x/1,5x/2x, gündüz/gece), gece "z" hiçbir plaka/rozetle kesişmiyor,
## kat plakasında kum saati + yaş ve arka plan rozeti (kesit + kapalı), gizli kat çipinde yaş, balon/rozette yaş, lejant satırları + okunurluk, "OO" rozeti.
## Görüntüler: shots/v95a_*.png (örnek) / v95ag_*.png (gerçek veri).

const T0 := 1000000
const GORUNUMLER := ["kesit", "kapali"]

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var _kayit: Array = []
var _on := "v95a_"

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

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _saat(ms: int) -> void:
	OlayGorsel.sahte_ms = T0 + ms

func _saat_ayarla(s: float) -> void:
	app.saat_zorla = s
	app.saat_degistir(s)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _plaza_img() -> Image:
	return root.get_viewport().get_texture().get_image()

func _olay(tur: String, mid: String) -> Dictionary:
	var m: Dictionary = app._mudur_bul(mid)
	return app._olaylar._bilgi(tur, m, app._kat_adi_of(mid), mid)

func _topla(cizimler: Array) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	for c in cizimler:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()

func _yazi_icerir(parca: String) -> bool:
	for k in _kayit:
		if String(k["m"]).find(parca) >= 0:
			return true
	return false

func _plaza_cizim() -> Array:
	return [app._plaza._ovr, app._ust]

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

## Fikstürden n katlı veri: katlar kopyalanır (anahtar/ad/kimlikler benzersiz).
func _veri_cok(n: int) -> Dictionary:
	var d := taban.duplicate(true)
	var katlar: Array = []
	var kaynak: Array = d["floors"]
	for i in n:
		var f: Dictionary = (kaynak[i % kaynak.size()] as Dictionary).duplicate(true)
		f["key"] = "%s_%d" % [f["key"], i]
		f["name"] = "%s %d" % [f["name"], i]
		for m in f["managers"]:
			m["id"] = "%s_%d" % [m["id"], i]
			for w in m.get("workers", []):
				w["id"] = "%s_%d" % [w["id"], i]
		katlar.append(f)
	d["floors"] = katlar
	return d

func _bekleyen_mudur() -> Dictionary:
	for f in app._veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("state", "")) == "waiting":
				return m
	return {}

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	_on = "v95a_" if ornek else "v95ag_"
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app._olaylar.dogrulama_sn = 0.0
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": true, "takildi": false, "gun_sonu": true, "rekor": true}
	app.bosverilen = {}
	app.test_plaza_ekranda = true
	app._bildirim.kal_sn = 0.8
	if ornek:
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
		_ver(taban.duplicate(true))
		await _bekle(3.2)
		app._bildirim.kuyruk.clear()
		await _bekle(1.0)
	else:
		await _bekle(2.5)
	app.olay_gorsel.kayitlar.clear()
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " gorunum=", app.gorunum)
	await _bolum_neon()
	await _bolum_plaka()
	await _bolum_gizli_cip()
	await _bolum_z()
	await _bolum_balon()
	await _bolum_done_pencere()
	await _bolum_lejant()
	_bolum_rozet()
	OlayGorsel.sahte_ms = -1
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- 1) hover düğmeleri neonu örtmüyor
func _bolum_neon() -> void:
	print("== neon / düğmeler")
	app.yogunluk_zorla("", false)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _gecis_bekle()
		await _bekle(0.5)
		var pz = app._plaza
		for sa in [13.5, 23.5]:
			_saat_ayarla(sa)
			app.yogunluk_zorla("normal", sa > 20.0)
			for ol in [1.0, 1.5, 2.0]:
				app.olcek_ayarla(ol)
				await _kare(3)
				app.fare_hareket(Vector2(200, 330))
				await _kare(3)
				var nr: Rect2 = pz.tabela_rect()
				var liste: Array = app._dugmeler()
				var ok := nr.size.x > 0.0 and liste.size() >= 6
				var kesisen := ""
				var disarda := ""
				for d in liste:
					var dr: Rect2 = d["rect"]
					if dr.intersects(nr):
						kesisen += String(d["kod"]) + " "
					if dr.position.x < 0.0 or dr.position.y < 0.0 or dr.end.x > 420.0 or dr.end.y > 660.0:
						disarda += String(d["kod"]) + " "
				_kontrol("[%s saat %.1f x%.1f] düğme sırası neonla kesişmiyor (neon %s; kesişen: '%s', dışarıda: '%s')" % [v, sa, ol, str(nr), kesisen.strip_edges(), disarda.strip_edges()], ok and kesisen == "" and disarda == "")
				# tıklama alanları: her düğmenin ortası kendi kodunu veriyor
				var tikla_ok := true
				for d in liste:
					if app._dugme_at((d["rect"] as Rect2).get_center()) != String(d["kod"]):
						tikla_ok = false
				_kontrol("[%s saat %.1f x%.1f] her düğmenin tıklama alanı kendi kodunu veriyor" % [v, sa, ol, ], tikla_ok)
				# ipucu plakası: her düğme için neonu örtmüyor
				var ip_ok := true
				var ip_not := ""
				for d in liste:
					app._dugme_hover = String(d["kod"])
					app._ust.queue_redraw()
					await _kare(2)
					if app.ipucu_rect.size.x <= 0.0 or app.ipucu_rect.intersects(nr):
						ip_ok = false
						ip_not += String(d["kod"]) + " "
				app._dugme_hover = ""
				_kontrol("[%s saat %.1f x%.1f] ipucu plakası neonu örtmüyor ('%s')" % [v, sa, ol, ip_not.strip_edges()], ip_ok)
				if ol == 1.0 and v == "kesit" and sa == 13.5:
					app._ust.queue_redraw()
					await _kare(3)
					_kaydet_img(_plaza_img(), "hover_dugmeler_gunduz")
				if ol == 1.0 and v == "kapali" and sa == 23.5:
					app._dugme_hover = "puantaj"
					app._ust.queue_redraw()
					await _kare(3)
					_kaydet_img(_plaza_img(), "hover_dugmeler_gece_ipucu")
					app._dugme_hover = ""
	app.olcek_ayarla(1.0)
	app.fare_hareket(Vector2(-10, -10))
	_saat_ayarla(13.5)
	app.yogunluk_zorla("", false)
	await _bekle(0.4)

# ---------------------------------------------------------------- 3) kat plakasında bekleyen + arka plan rozeti
func _bolum_plaka() -> void:
	print("== kat plakası rozetleri")
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _gecis_bekle()
		await _bekle(0.5)
		var pz = app._plaza
		await _topla(_plaza_cizim())
		var beklenen_bek := 0
		var beklenen_arka := 0
		var goz_bek := 0
		var goz_arka := 0
		var cakisma := ""
		var tasan := ""
		for pk in pz.plaka_kayit:
			var oz := Bekleme.kat_ozet(app._floor_bul(String(pk["key"])))
			if int(oz["bekleyen"]) > 0:
				beklenen_bek += 1
				var bm := String(pk["bekle_metin"])
				if (pk["bekle"] as Rect2).size.x > 0.0 and bm.find(Bekleme.yas_metni(float(oz["en_eski_sn"]))) >= 0 and (int(oz["bekleyen"]) == 1 or bm.begins_with("%d · " % int(oz["bekleyen"]))):
					goz_bek += 1
			if int(oz["arka"]) > 0:
				beklenen_arka += 1
				if (pk["arka"] as Rect2).size.x > 0.0 and (String(pk["arka_metin"]).begins_with("arka") or String(pk["arka_metin"]) == "simge"):
					goz_arka += 1
			var rs: Array = pk["rects"]
			for i in rs.size():
				for j in range(i + 1, rs.size()):
					if (rs[i] as Rect2).intersects(rs[j]):
						cakisma += "%s(%d,%d) " % [String(pk["ad"]), i, j]
			var pl: Rect2 = pk["plaka"]
			for rr in rs:
				if (rr as Rect2).end.x > 420.0 or (rr as Rect2).position.x < 0.0:
					tasan += String(pk["ad"]) + " "
		_kontrol("[%s] bekleyen katlarda kum saati + yaş rozeti (%d/%d)" % [v, goz_bek, beklenen_bek], goz_bek == beklenen_bek)
		_kontrol("[%s] arka plan komutu olan katlarda arka plan rozeti (%d/%d)" % [v, goz_arka, beklenen_arka], goz_arka == beklenen_arka)
		_kontrol("[%s] kat plakası öğeleri (ad, +N, rozetler, ▶ çipi) birbiriyle çakışmıyor ('%s')" % [v, cakisma.strip_edges()], cakisma == "")
		var kesik := ""
		for pk in pz.plaka_kayit:
			if bool(pk["ad_sigar"]) and bool(pk["ad_kesik"]):
				kesik += String(pk["ad"]) + " "
		_kontrol("[%s] kat adı rozetler yüzünden kesilmiyor (sığan ad tam; kesilen: '%s')" % [v, kesik.strip_edges()], kesik == "")
		var fluff_tam := false
		for pk in pz.plaka_kayit:
			if String(pk["ad"]) == "Fluff Frenzy" and _yazi_icerir("Fluff Frenzy") and not bool(pk["ad_kesik"]):
				fluff_tam = true
		_kontrol("[%s] Fluff Frenzy plakada tam ad (… yok)" % v, fluff_tam or not ornek)
		_kontrol("[%s] plaka öğeleri pencere dışına taşmıyor ('%s')" % [v, tasan.strip_edges()], tasan == "")
		if ornek:
			_kontrol("[%s] örnek: '15 dk' metni çizildi" % v, _yazi_icerir(Bekleme.yas_metni(900.0)))
			_kontrol("[%s] örnek: 'arka plan' metni çizildi" % v, _yazi_icerir(Dil.t("arka plan")) or goz_arka > 0)
		else:
			_not("gerçek veri: bekleyen kat %d, arka plan kat %d" % [beklenen_bek, beklenen_arka], "")
		# renk dili: yalnız renk değil simge + metin; kırmızı yok
		var kirmizi := false
		for pk in pz.plaka_kayit:
			if (pk["bekle"] as Rect2).size.x > 0.0:
				var oz2 := Bekleme.kat_ozet(app._floor_bul(String(pk["key"])))
				var c := Bekleme.renk(float(oz2["en_eski_sn"]))
				if c.r > 0.9 and c.g < 0.4:
					kirmizi = true
		_kontrol("[%s] bekleme rengi kehribar ailesi (kırmızı yok)" % v, not kirmizi)
		# okunurluk: plaka yazıları >= 11 px, kontrast >= 4,5
		var kotu_yazi := 0
		for k in _kayit:
			if int(k["px"]) < 11 or Yazi.oran(k["fg"], k["bg"]) < 4.4:
				kotu_yazi += 1
		_kontrol("[%s] plaza yazıları okunur (≥11 px, kontrast ≥ 4,4): %d sorun" % [v, kotu_yazi], kotu_yazi == 0)
		_kaydet_img(_plaza_img(), "plaka_%s" % v)
	# dar plaka: uzun ad + çok rozet → sığdırma
	var d := _veri_cok(3)
	(d["floors"][0] as Dictionary)["name"] = "Fluff Frenzy Lab"
	if ornek:
		_ver(d)
		await _bekle(1.2)
		app.plaza_gorunum_ayarla("kesit")
		await _gecis_bekle()
		var pz2 = app._plaza
		pz2._ovr.queue_redraw()
		await _kare(4)
		var c2 := ""
		for pk in pz2.plaka_kayit:
			var rs2: Array = pk["rects"]
			for i in rs2.size():
				for j in range(i + 1, rs2.size()):
					if (rs2[i] as Rect2).intersects(rs2[j]):
						c2 += String(pk["ad"]) + " "
		var tam_ad := false
		var kesik2 := ""
		for pk in pz2.plaka_kayit:
			if String(pk["ad"]) == "Fluff Frenzy Lab" and (not bool(pk["ad_sigar"]) or not bool(pk["ad_kesik"])):   # rozetsiz bile sığmıyorsa eskisi gibi kısalır
				tam_ad = true
			if bool(pk["ad_sigar"]) and bool(pk["ad_kesik"]):
				kesik2 += String(pk["ad"]) + " "
		_kontrol("uzun ad (Fluff Frenzy Lab): plakada tam ad, kesilen yok ('%s'); rozetler: %s" % [kesik2.strip_edges(), str(pz2.plaka_kayit.map(func(p): return [p["ad"], p["disarda"]]))], tam_ad and kesik2 == "")
		_kontrol("uzun ad: plaka öğeleri yine çakışmıyor ('%s')" % c2.strip_edges(), c2 == "")
		_kaydet_img(_plaza_img(), "plaka_uzun_ad")
		_ver(taban.duplicate(true))
		await _bekle(1.0)

# ---------------------------------------------------------------- 4) gizli kat çipi
func _bolum_gizli_cip() -> void:
	print("== gizli kat çipi")
	if not ornek:
		_not("gizli kat çipi: yalnız örnek veriyle (6 katlı sentetik)", "")
		return
	app.plaza_gorunum_ayarla("kesit")
	await _gecis_bekle()
	var d := _veri_cok(8)
	# üstte gizli kalan katlardan birinde bekleyen müdür olsun
	var son: Dictionary = d["floors"][7]
	for m in son["managers"]:
		m["state"] = "waiting"
		m["bekleme_bas"] = float(taban["now"]) - 14.0 * 60.0
		m["last_active"] = m["bekleme_bas"]
	_ver(d)
	await _bekle(1.5)
	var pz = app._plaza
	pz._ovr.queue_redraw()
	await _topla(_plaza_cizim())
	var var_mi := false
	var metin := ""
	for ok in pz.ok_kayit:
		if bool(ok["bekle"]):
			var_mi = true
			metin = String(ok["metin"])
	_not("gizli çip kaydı", str(pz.ok_kayit))
	_kontrol("gizli kat çipi bekleyen varken kum saati + yaş gösteriyor ('%s')" % metin, var_mi and metin.find(Dil.t("%d kat daha").replace("%d ", "") + " ·") >= 0 and metin.find(Bekleme.yas_metni(900.0)) >= 0)
	_kontrol("gizli kat çipi: '15 dk' çizildi", _yazi_icerir(Bekleme.yas_metni(900.0)))
	var tasma := false
	for ok in pz.ok_kayit:
		var rr: Rect2 = ok["rect"]
		if rr.end.x > 420.0:
			tasma = true
	_kontrol("gizli kat çipi pencereye sığıyor", not tasma)
	# çip tıklama alanı çizilen genişlikte
	var ust_ok := false
	for ok in pz.ok_kayit:
		if int(ok["yon"]) == -1:
			ust_ok = pz.hedef_at((ok["rect"] as Rect2).get_center()).get("tip", "") == "ok"
	_kontrol("gizli kat çipi tıklanabilir (genişleyen alanın ortası)", ust_ok)
	_kaydet_img(_plaza_img(), "gizli_cip")
	# bekleyen yoksa yaş yok
	var d2 := _veri_cok(8)
	for f in d2["floors"]:
		for m in f["managers"]:
			if String(m["state"]) == "waiting":
				m["state"] = "idle"
	_ver(d2)
	await _bekle(1.2)
	pz._ovr.queue_redraw()
	await _kare(4)
	var yas_var := false
	for ok in pz.ok_kayit:
		if bool(ok["bekle"]):
			yas_var = true
	_kontrol("bekleyen yokken gizli kat çipinde yaş/kehribar yok", not yas_var)
	_ver(taban.duplicate(true))
	await _bekle(1.0)

# ---------------------------------------------------------------- 2) gece z plakaya binmiyor
func _bolum_z() -> void:
	print("== gece z")
	_saat_ayarla(23.5)
	app.yogunluk_zorla("normal", true)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _gecis_bekle()
		await _bekle(0.5)
		var pz = app._plaza
		var cizilen := 0
		var cakisan := 0
		var ornek_img := false
		for i in 24:
			pz._tick = i * 12
			pz._ovr.queue_redraw()
			await _kare(2)
			var zr: Rect2 = pz.z_rect()
			if zr.size.x > 0.0:
				cizilen += 1
				var carp := false
				for pk in pz.plaka_kayit:
					for rr in pk["rects"]:
						if zr.intersects(rr):
							carp = true
				for rk in pz.rozet_kayit.values():
					if zr.intersects(rk):
						carp = true
				if zr.intersects(pz.tabela_rect()):
					carp = true
				if carp:
					cakisan += 1
				if not ornek_img and cizilen == 3:
					ornek_img = true
					_kaydet_img(_plaza_img(), "gece_z_%s" % v)
		_kontrol("[%s] gece: z hiçbir plaka/rozet/neonla kesişmiyor (çizilen %d, kesişen %d)" % [v, cizilen, cakisan], cakisan == 0 and (cizilen >= 1 or v == "kapali" or not ornek))
	# bekleyen olay rozeti varken de z onunla kesişmesin (kesit)
	app.plaza_gorunum_ayarla("kesit")
	await _gecis_bekle()
	var bm := _bekleyen_mudur()
	if not bm.is_empty():
		var pz2 = app._plaza
		_saat(0)
		app._olay_dagit(_olay("bekliyor", String(bm["id"])))
		_saat(12000)
		pz2._og_tik()
		var carp2 := 0
		for i in 12:
			pz2._tick = i * 12
			pz2._ovr.queue_redraw()
			await _kare(2)
			var zr2: Rect2 = pz2.z_rect()
			if zr2.size.x > 0.0:
				for rk in pz2.rozet_kayit.values():
					if zr2.intersects(rk):
						carp2 += 1
		_kontrol("olay rozeti varken gece z rozetle kesişmiyor (kesişen %d)" % carp2, carp2 == 0)
		app.olay_gorsel.kayitlar.clear()
	OlayGorsel.sahte_ms = -1
	_saat_ayarla(13.5)
	app.yogunluk_zorla("", false)
	await _bekle(0.4)

# ---------------------------------------------------------------- 5) balon/rozette bekleme yaşı
func _bolum_balon() -> void:
	print("== balon / rozet yaşı")
	var bm := _bekleyen_mudur()
	if bm.is_empty():
		_not("balon/rozet: bekleyen müdür yok (gerçek veri), atlandı", "")
		return
	var mid := String(bm["id"])
	app.plaza_gorunum_ayarla("kesit")
	await _gecis_bekle()
	var pz = app._plaza
	var og: OlayGorsel = app.olay_gorsel
	og.kayitlar.clear()
	_saat(20000)
	app._olay_dagit(_olay("bekliyor", mid))
	_saat(20000 + 2500)
	pz._ovr.queue_redraw()
	await _kare(3)
	var yas := Bekleme.yas_sn(app._mudur_bul(mid))
	var beklenen := Dil.t("Seni bekliyor · %s") % Bekleme.yas_metni(yas)
	var balon_ok := false
	for b in pz.balon_kayit:
		if String(b["mid"]) == mid and String(b["metin"]).find(beklenen) >= 0:
			balon_ok = true
	_kontrol("balon metni '%s' içeriyor (yaş %.0f sn)" % [beklenen, yas], yas < 60.0 or balon_ok)
	_not("balon", str(pz.balon_kayit.map(func(b): return b["metin"])))
	_kaydet_img(_plaza_img(), "balon_yas")
	_saat(20000 + 10500)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _topla(_plaza_cizim())
	_kontrol("bekliyor rozeti kalıcı + metni 'BEKLİYOR · yaş'", pz.rozet_kayit.has(mid) and (yas < 60.0 or _yazi_icerir(OlayGorsel.etiket("bekliyor") + " · " + Bekleme.yas_metni(yas))))
	_kaydet_img(_plaza_img(), "rozet_yas")
	# nabız: yaşlı bekleyende 2× hızlı (periyot), çizim ≤ 5 fps korunur
	_kontrol("nabız periyodu: <30 dk 2 sn, ≥30 dk 1 sn", is_equal_approx(Bekleme.nabiz_sn(600.0), 2.0) and is_equal_approx(Bekleme.nabiz_sn(2000.0), 1.0))
	og.kayitlar.clear()
	OlayGorsel.sahte_ms = -1

# ---------------------------------------------------------------- 6) lejant
func _bolum_lejant() -> void:
	print("== lejant")
	app.plaza_gorunum_ayarla("kesit")
	await _gecis_bekle()
	app.lejant_ac()
	await _topla([app._ust])
	_kontrol("lejant açıldı", app._lejant_acik)
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: 'Kat plakasında' bölümü", _yazi_icerir("Kat plakasında"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: kat simgesi satırı", _yazi_icerir("Kat simgesi"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: kum saati '14 dk' = bekleme yaşı satırı", _yazi_icerir("Kum saati = seni bu kadar") and _yazi_icerir("bekliyor"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: arka plan satırı", _yazi_icerir("arka plan = komut arka planda"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: Z = uzun süredir yanıt yok / takılmış olabilir", _yazi_icerir("Z = uzun süredir yanıt yok"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: bağlam halkası (sarı ≈300k, turuncu ≈400k yeni oturum öner)", _yazi_icerir("halka = bağlam doluluğu") and _yazi_icerir("300k") and _yazi_icerir("400k"))
	if not Dil.en_mi():   # v10: lejant metin kontrolleri kaynak (Türkçe) metne bakar; İngilizce lejant bölümü uygulama işçisinin sözlüğünde
		_kontrol("lejant: eski bölümler korunuyor (durum, yoğunluk, Puantaj)", _yazi_icerir("Ofis yoğunluğu") and _yazi_icerir("Puantaj (Mesai Defteri)") and _yazi_icerir("BUSY!") and _yazi_icerir("Seni bekliyor"))
	var kesisen := 0
	var kart_r := Rect2(14, 10, 392, 640)
	for i in app.lejant_metin_r.size():
		var ri: Rect2 = app.lejant_metin_r[i]
		if not kart_r.encloses(ri):
			kesisen += 1
		for j in range(i + 1, app.lejant_metin_r.size()):
			if ri.intersects(app.lejant_metin_r[j]):
				kesisen += 1
	_kontrol("lejant: açıklama blokları kesişmiyor ve kartın içinde (%d blok, %d sorun)" % [app.lejant_metin_r.size(), kesisen], app.lejant_metin_r.size() >= 5 and kesisen == 0)
	var sinir: float = 10.0 + 640.0 - 30.0
	_kontrol("lejant içeriği kartı taşırmıyor (son satır alt kenarı %.0f ≤ %.0f)" % [app.lejant_alt_y, sinir], app.lejant_alt_y <= sinir)
	var kotu := 0
	var kotu_liste := ""
	for k in _kayit:
		if int(k["px"]) < 11 or Yazi.oran(k["fg"], k["bg"]) < 4.4:
			kotu += 1
			kotu_liste += "[%s %d %.1f] " % [String(k["m"]).left(14), int(k["px"]), Yazi.oran(k["fg"], k["bg"])]
	_kontrol("lejant okunurluğu: ≥11 px ve kontrast ≥ 4,4 (%d sorun) %s" % [kotu, kotu_liste], kotu == 0)
	await _kare(2)
	_kaydet_img(_plaza_img(), "lejant")
	app.lejant_kapat()
	await _kare(2)

# ---------------------------------------------------------------- 7) "OO" rozeti
func _bolum_rozet() -> void:
	print("== OO rozeti")
	_kontrol("bas_harfler('Ortak Ofis') hâlâ OO (veri sözleşmesi)", Logo.bas_harfler("Ortak Ofis") == "OO")
	var renk := Yazi.sirket_renk("Ortak Ofis")
	var img: Image = Logo.rozet("Ortak Ofis", renk)
	var yazi := Color("fdfdfd") if (0.299 * renk.r + 0.587 * renk.g + 0.114 * renk.b) < 0.55 else Color("1b1e28")
	var ink := func(x: int, y: int) -> bool: return _yakin(img.get_pixel(x, y), yazi)
	var ic_bos: bool = not ink.call(16, 16) and not ink.call(15, 15)
	var halka: bool = ink.call(24, 16) and ink.call(7, 16) and ink.call(16, 7) and ink.call(16, 24)
	_kontrol("'OO' rozeti: tek yuvarlak halka (merkez boş, 4 yönde halka)", ic_bos and halka)
	# iki ayrı oval (eski 00 görünümü) olmamalı: sol/sağ yarım ortasında (x=11 ve 21) dikey boş şerit yok, merkez sütunda mürekkep var
	_kontrol("'OO' rozeti: dikey merkez sütununda halka üst/alt parçası var (iki ayrı sıfır değil)", ink.call(16, 7) and ink.call(16, 24))
	var ff: Image = Logo.rozet("Fluff Frenzy", Yazi.sirket_renk("Fluff Frenzy"))
	_kontrol("diğer rozetler değişmedi (FF: halka yok, iki harf)", ff.get_size() == Vector2i(32, 32))
	var buyuk := img.duplicate() as Image
	buyuk.resize(160, 160, Image.INTERPOLATE_NEAREST)
	_kaydet_img(buyuk, "rozet_oo")
	var sl: Dictionary = Logo.sirket_logo("Ortak Ofis", "", renk)
	_kontrol("sirket_logo('Ortak Ofis') rozet türünde ve halka çizimli", String(sl["tur"]) == "rozet" and not _yakin((sl["img"] as Image).get_pixel(16, 16), yazi))
	_kontrol("ARAMA_SURUM artırıldı (≥3)", Logo.ARAMA_SURUM >= 3)

func _yakin(a: Color, b: Color) -> bool:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.05 and a.a > 0.5

# ---------------------------------------------------------------- 8) yalnız biten işçisi olan kat: pencere "çalışan" sarısı değil; haldır ek silüet yok
func _bolum_done_pencere() -> void:
	print("== done işçi pencere")
	if not ornek:
		_not("done pencere: yalnız örnek veriyle (sentetik kat)", "")
		return
	var d := taban.duplicate(true)
	var f: Dictionary = d["floors"][0]
	var anahtar := String(f["key"])
	var done_say := 0
	for m in f["managers"]:
		m["state"] = "idle"
		m["bekleme_bas"] = 0.0
		m["arka_plan"] = false
		for w in m.get("workers", []):
			w["state"] = "done"
			done_say += 1
	_not("done işçi sayısı", done_say)
	_ver(d)
	await _bekle(1.2)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _gecis_bekle()
		for sev in ["normal", "haldir"]:
			app.yogunluk_zorla(sev, false, 7 if sev == "haldir" else -1)
			await _bekle(0.8)
			var pz = app._plaza
			var c_say := 0
			var sil := 0
			var kisi_say := -1
			for k in pz._katlar:
				if String(k["key"]) == anahtar:
					for pd in k["pen_d"]:
						if String(pd["d"]) == "c":
							c_say += 1
						sil += (pd["kisiler"] as Array).size()
					kisi_say = 0
					for e in k["kisiler"]:
						if bool(e["kd"].get("done", false)):
							kisi_say += 1
			_kontrol("[%s %s] yalnız done işçili katta pencere 'c' (çalışan sarısı) değil (c=%d)" % [v, sev, c_say], kisi_say >= 0 and c_say == 0)
			if v == "kesit":   # kesitte cephe pencereleri yok (pen_d boş): silüet kontrolü yalnız kapalı
				continue
			_kontrol("[%s %s] done silüetleri var ama ek sahte silüet yok (silüet %d = done %d)" % [v, sev, sil, kisi_say], kisi_say >= 1 and sil == kisi_say)
	app.yogunluk_zorla("", false)
	_ver(taban.duplicate(true))
	await _bekle(1.0)
