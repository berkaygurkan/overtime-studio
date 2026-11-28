extends SceneTree
## Overtime v9d testi: plaza görünümü kesit / kapali (kapali = eski karma: üstüne gelince açılır) + buzlu cam gölgeleri.
## YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_plaza_gorunum.gd -Zaman 300
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/ekran_plaza_gorunum.gd -Zaman 300
## Üç görünümün her biri için: kat tıklaması, kaydırma, olay yanıp sönme + rozet + balon, çokgen, okunurluk; karmada hover açılıp kapanma;
## kapalıda pencere durumları (sarı/kehribar/karanlık), gece, yoğun. Sonda gerçek veriyle (-Ornek 0) karşılaştırma görüntüleri: shots/v9_plaza_*.png
## (-Ornek 1: shots/v9o_plaza_*.png).

const T0 := 1000000
const GORUNUMLER := ["kesit", "kapali"]
const YESIL := Color("4cc38a")
const AMBER := Color("f5b83d")

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var tum := {}
var _kayit: Array = []
var _on := "v9d_"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _saat_ayarla(s: float) -> void:
	app.saat_zorla = s   # uygulama 30 sn'de bir saati saat_zorla ile eşitler
	app.saat_degistir(s)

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

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _plaza_img() -> Image:
	return root.get_viewport().get_texture().get_image()

func _olay(tur: String, mid: String) -> Dictionary:
	var m: Dictionary = app._mudur_bul(mid)
	return app._olaylar._bilgi(tur, m, app._kat_adi_of(mid), mid)

func _uzak(p: Color, c: Color) -> float:
	return Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length()

## Çokgenin 8 px içeri çekilmişinin içindeki piksellerde rengin baskınlık oranı.
func _oran_poli(img: Image, poli: PackedVector2Array, c: Color, esik := 0.27) -> float:
	var ic := Geometry2D.offset_polygon(poli, -8.0)
	if ic.is_empty():
		return 0.0
	var p0: PackedVector2Array = ic[0]
	var r := Rect2(p0[0], Vector2.ZERO)
	for q in p0:
		r = r.expand(q)
	var n := 0
	var top := 0
	for y in range(int(r.position.y), int(r.end.y)):
		for x in range(int(r.position.x), int(r.end.x)):
			if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), p0):
				continue
			top += 1
			var px := img.get_pixel(x, y)
			if px.a > 0.5 and _uzak(px, c) < esik:
				n += 1
	return float(n) / float(maxi(top, 1))

## Dörtgen listesi (pencereler) içinde rengin baskınlık oranı (her dörtgenin ortasındaki %60).
func _oran_pen(img: Image, quads: Array, c: Color, esik := 0.2) -> float:
	var n := 0
	var top := 0
	for q in quads:
		for iy in 8:
			for ix in 8:
				var u := 0.2 + 0.6 * (float(ix) + 0.5) / 8.0
				var v := 0.2 + 0.6 * (float(iy) + 0.5) / 8.0
				var p := _quad_nokta(q, u, v)
				top += 1
				var px := img.get_pixel(clampi(int(p.x), 0, img.get_width() - 1), clampi(int(p.y), 0, img.get_height() - 1))
				if px.a > 0.5 and _uzak(px, c) < esik:
					n += 1
	return float(n) / float(maxi(top, 1))

## Dörtgen [sol-alt, sağ-alt, sağ-üst, sol-üst] içinde u (soldan), v (alttan) noktası.
func _quad_nokta(q: PackedVector2Array, u: float, v: float) -> Vector2:
	var alt: Vector2 = q[0].lerp(q[1], u)
	var ust: Vector2 = q[3].lerp(q[2], u)
	return alt.lerp(ust, v)

func _piksel(img: Image, p: Vector2) -> Color:
	return img.get_pixel(clampi(int(p.x), 0, img.get_width() - 1), clampi(int(p.y), 0, img.get_height() - 1))

func _topla(ad: String, cizimler: Array) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	for c in cizimler:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()
	for k in _kayit:
		var key := "%d|%s|%s" % [k["px"], (k["fg"] as Color).to_html(false), (k["bg"] as Color).to_html(false)]
		if not tum.has(key):
			tum[key] = {"m": k["m"], "px": k["px"], "fg": k["fg"], "bg": k["bg"], "nerede": [ad]}

func _yazi_icerir(parca: String) -> bool:
	for k in _kayit:
		if String(k["m"]).find(parca) >= 0:
			return true
	return false

func _plaza_cizim() -> Array:
	return [app._plaza._ovr, app._ust]

## v9a: sabit duvar saati yerine geçiş (_gecis) bitene kadar bekle.
func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(2)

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

func _poli_alan(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return absf(a) * 0.5

## Fikstürden 8 katlı sentetik veri (kaydırma denemesi): katlar kopyalanır, anahtar/ad/oturum kimlikleri benzersiz.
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

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	_on = "v9do_" if ornek else "v9d_"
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
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(taban.duplicate(true))
	await _bekle(3.2)   # ilk veri olay üretir: kartlar bitsin
	app._bildirim.kuyruk.clear()
	await _bekle(1.5)
	app.olay_gorsel.kayitlar.clear()
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " mod=", app.mod, " gorunum=", app.gorunum, " plaza_gorunum=", app.plaza_gorunum)
	_kontrol("varsayılan plaza görünümü kapali (ayar/ortam yok)", app.plaza_gorunum == "kapali" and app._plaza.gorunum_tipi == "kapali")
	await _bolum_menu()
	_bolum_gecis()
	for v in GORUNUMLER:
		await _gorunum_testi(v)
	await _bolum_kapali_ozel()
	await _bolum_golge()
	await _bolum_z()
	await _bolum_geri_balon()
	await _bolum_ekranlar()
	_bolum_okunurluk()
	OlayGorsel.sahte_ms = -1
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- menü / ayar
func _bolum_menu() -> void:
	var t: Tepsi = app._tepsi
	t._doldur()
	var idx := -1
	for i in t.menu.item_count:
		if t.menu.get_item_text(i) == "Plaza görünümü":
			idx = i
	_kontrol("tepsi: 'Plaza görünümü' alt menüsü var (2 seçenek, kapalı işaretli)", idx >= 0 and t._alt_gorunum.item_count == 2 and t._alt_gorunum.is_item_checked(1) and not t._alt_gorunum.is_item_checked(0))
	t._calistir(70)
	_kontrol("tepsi: id 70 -> kesit (ayar + sahne)", app.plaza_gorunum == "kesit" and app._plaza.gorunum_tipi == "kesit" and app.pg_secildi)
	t._doldur()
	_kontrol("tepsi: seçim işareti kesite geçti", t._alt_gorunum.is_item_checked(0) and not t._alt_gorunum.is_item_checked(1))
	t._calistir(71)
	_kontrol("tepsi: id 71 -> kapali", app.plaza_gorunum == "kapali" and app._plaza.gorunum_tipi == "kapali")
	# eski 'karma' ayar değeri kapali ile eşdeğer
	app.plaza_gorunum_ayarla("kesit")
	app.plaza_gorunum_ayarla("karma")
	_kontrol("eski 'karma' değeri kapali sayılıyor (uygulama + sahne)", app.plaza_gorunum == "kapali" and app._plaza.gorunum_tipi == "kapali")
	app._plaza.gorunum_tipi_ayarla("kesit")
	app._plaza.gorunum_tipi_ayarla("karma")
	_kontrol("sahne: gorunum_tipi_ayarla('karma') -> kapali", app._plaza.gorunum_tipi == "kapali")
	# sağ tık menüsü: Plaza görünümü ›
	app.menu_ac(Vector2(200, 300))
	var var_mi := false
	var pgm_i := -1
	for i in app._menu_ogeler.size():
		if String(app._menu_ogeler[i]["eylem"]) == "pgm":
			var_mi = true
			pgm_i = i
	_kontrol("sağ tık menüsü: 'Plaza görünümü ›' satırı var", var_mi)
	if var_mi:
		var rc: Rect2 = app._menu_ogeler[pgm_i]["rect"]
		app.fare_tikla(rc.get_center(), MOUSE_BUTTON_LEFT)
		var acik_alt: bool = app._menu_acik and app._menu_alt == "gorunum"
		var secenek := 0
		for o in app._menu_ogeler:
			if String(o["eylem"]).begins_with("pg:"):
				secenek += 1
		_kontrol("sağ tık menüsü: alt menü açıldı (2 görünüm seçeneği, kapalı işaretli)", acik_alt and secenek == 2 and bool(app._menu_ogeler[1]["secili"]))
		app.fare_tikla((app._menu_ogeler[0]["rect"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
		_kontrol("sağ tık menüsü: 'Kesit' seçilince görünüm kesit ve menü kapandı", app.plaza_gorunum == "kesit" and not app._menu_acik)
	app.plaza_gorunum_ayarla("kapali")
	var ayar_dosya := FileAccess.get_file_as_string(app._ayar_yol)
	_kontrol("ayar: plaza_gorunum + pg_secildi dosyaya yazılıyor", ayar_dosya.find("\"plaza_gorunum\":\"kapali\"") >= 0 and ayar_dosya.find("\"pg_secildi\":true") >= 0)
	await _bekle(0.3)

# ---------------------------------------------------------------- görünüm başına kontroller
func _gorunum_testi(v: String) -> void:
	print("== görünüm ", v)
	app.plaza_gorunum_ayarla(v)
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	var pz = app._plaza
	var kapali := v != "kesit"
	_kontrol("[%s] sahne tipi ve katlar (%d kat)" % [v, pz.kat_sayisi()], pz.gorunum_tipi == v and pz.kat_sayisi() >= 2)
	var cephe_ok := true
	for k in pz._katlar:
		if (k["cephe"] != null) != kapali:
			cephe_ok = false
	_kontrol("[%s] cephe düğümü %s" % [v, "var" if kapali else "yok (bugünkü görünüm)"], cephe_ok)
	# --- kat tıklaması
	var acilan := 0
	var dogru := 0
	for k in pz._katlar:
		var p := _kat_noktasi(k)
		if p.x < 0:
			continue
		app.fare_hareket(p)
		await _kare(2)
		app.fare_tikla(p, MOUSE_BUTTON_LEFT)
		await _gecis_bekle()
		acilan += 1
		var anah := String(k["key"])
		if app.gorunum == "ofis" and app._kat_key == anah and String(app._ofis.floor_d.get("key", "")) == anah:
			dogru += 1
		else:
			print("  YANLIS: kat ", k["ad"], " key=", anah, " -> ", app.gorunum, " ", app._kat_key)
		app.geri()
		await _gecis_bekle()
		app.fare_hareket(Vector2(-50, -50))
		await _kare(2)
	_kontrol("[%s] kat tıklaması: her kat kendi ofisini açtı (%d/%d)" % [v, dogru, acilan], acilan >= 2 and dogru == acilan)
	# kapalıda kişi isabeti yok (cephe arkası), kesitte var
	var kisi_isabet := 0
	for k in pz._katlar:
		for e in k["kisiler"]:
			var r: Rect2 = e["rect"]
			if r.size.x > 0.0 and String(pz.hedef_at(r.get_center()).get("tip", "")) == "kisi":
				kisi_isabet += 1
	_kontrol("[%s] kişi tıklama isabeti: kesit>0, kapalı/karma(kapalı kat)=0 (%d)" % [v, kisi_isabet], (kisi_isabet > 0) if not kapali else (kisi_isabet == 0))
	# --- kaydırma (8 sentetik kat)
	_ver(_veri_cok(8))
	await _bekle(0.8)
	var anah0: Array = []
	for k in pz._katlar:
		anah0.append(String(k["key"]))
	_kontrol("[%s] kaydırma: 8 katta 5 görünür, kaydırılabilir" % v, pz.kat_sayisi() == 5 and pz.kaydirilabilir())
	var off0: int = pz._off
	app.fare_tekerlek(-1)
	await _kare(3)
	var anah1: Array = []
	for k in pz._katlar:
		anah1.append(String(k["key"]))
	var wheel_ok: bool = pz._off != off0 and anah1 != anah0
	app.fare_tekerlek(1)
	app.fare_tekerlek(1)
	app.fare_tekerlek(1)
	app.fare_tekerlek(1)
	await _kare(3)
	var anah2: Array = []
	for k in pz._katlar:
		anah2.append(String(k["key"]))
	_kontrol("[%s] kaydırma: tekerlek katları değiştirdi (off %d -> %d) ve geri döndü" % [v, off0, pz._off], wheel_ok and anah2 == anah0)
	app.tus(KEY_PAGEUP)
	await _kare(3)
	var pg_ok: bool = pz._off != off0
	app.tus(KEY_PAGEDOWN)
	await _kare(3)
	_kontrol("[%s] kaydırma: PgUp/PgDn çalışıyor" % v, pg_ok and pz._off == off0)
	# kaydırınca tıklama yeni görünen katı açıyor
	app.fare_tekerlek(-1)
	await _kare(3)
	var k_son: Dictionary = pz._katlar[pz._katlar.size() - 1]
	var ps := _kat_noktasi(k_son)
	app.fare_hareket(ps)
	await _kare(2)
	app.fare_tikla(ps, MOUSE_BUTTON_LEFT)
	await _gecis_bekle()
	_kontrol("[%s] kaydırdıktan sonra tıklama doğru katı açıyor (%s)" % [v, String(k_son["ad"])], app.gorunum == "ofis" and app._kat_key == String(k_son["key"]))
	app.geri()
	await _gecis_bekle()
	app.fare_hareket(Vector2(-50, -50))
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	pz = app._plaza
	# --- olay: bitti (yeşil) yanıp sönme, rozet, balon
	var og: OlayGorsel = app.olay_gorsel
	og.kayitlar.clear()
	var key: String = pz.kat_key_of_mid("m3")
	_kontrol("[%s] m3 (MarketSuite) bir kata bağlı" % v, key != "")
	var kat: Dictionary = {}
	for k in pz._katlar:
		if String(k["key"]) == key:
			kat = k
	_saat(0)
	app._olay_dagit(_olay("bitti", "m3"))
	var rp: PackedVector2Array = pz.kat_on(key)
	var oran := {}
	for t in [200, 550, 900, 1250, 1600, 2500]:
		_saat(t)
		await _kare(1)
		pz._ovr.queue_redraw()
		await _kare(3)
		var img := _plaza_img()
		if kapali:
			oran[t] = _oran_pen(img, kat["pen"], YESIL)
		else:
			oran[t] = _oran_poli(img, rp, YESIL)
		if t == 200:
			_kaydet_img(img, "test_%s_flash" % v)
	_not("[%s] yeşil oran t(ms)" % v, oran)
	var acik_e := 0.7 if kapali else 0.45
	var kapali_e := 0.05 if kapali else 0.15
	_kontrol("[%s] yanıp sönme %s: 0,2 sn açık (%.2f > %.2f)" % [v, "cephe pencerelerinde" if kapali else "katta", oran[200], acik_e], oran[200] > acik_e)
	_kontrol("[%s] yanıp sönme: 0,55 sn kapalı (%.2f < %.2f), 0,9 sn açık (%.2f), 1,25 kapalı (%.2f), 1,6 açık (%.2f)" % [v, oran[550], kapali_e, oran[900], oran[1250], oran[1600]], oran[550] < kapali_e and oran[900] > acik_e and oran[1250] < kapali_e and oran[1600] > acik_e)
	_kontrol("[%s] yanıp sönme 3 kez bitince söndü (t=2,5 sn: %.2f)" % [v, oran[2500]], oran[2500] < kapali_e)
	var bk: Array = pz.balon_kayit
	_kontrol("[%s] balon: 1 balon, doğru kat, pencere içinde" % v, bk.size() == 1 and String(bk[0]["kat_key"]) == key and Rect2(0, 0, 420, 660).encloses(bk[0]["rect"]))
	if bk.size() == 1 and pz._lobi_blok.size.x > 0.0:
		_kontrol("[%s] balon lobi/Puantaj tabelasını örtmüyor (balon %s, tabela %s)" % [v, str(bk[0]["rect"]), str(pz._lobi_blok)], not (bk[0]["rect"] as Rect2).intersects(pz._lobi_blok))
	await _topla("%s balon" % v, _plaza_cizim())
	_kontrol("[%s] balon metni çiziliyor" % v, _yazi_icerir("işi bitti"))
	_saat(10500)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("[%s] rozet 10 sn sonra görünür (bitti, m3), balon kapandı" % v, pz.rozet_kayit.has("m3") and pz.balon_kayit.is_empty())
	if pz.rozet_kayit.has("m3"):
		var rr: Rect2 = pz.rozet_kayit["m3"]
		var pc := _piksel(_plaza_img(), Vector2(rr.position.x + rr.size.x - 5, rr.get_center().y))
		_kontrol("[%s] rozet yeşil zeminli (piksel uzaklığı %.2f)" % [v, _uzak(pc, YESIL)], _uzak(pc, YESIL) < 0.12)
	await _topla("%s rozet" % v, _plaza_cizim())
	_kontrol("[%s] rozet metni 'BİTTİ'" % v, _yazi_icerir("BİTTİ"))
	og.kayitlar.clear()
	# bekliyor: rozet + balon (kehribar pencere rengiyle karışmasın diye yalnız varlık)
	_saat(20000)
	app._olay_dagit(_olay("bekliyor", "m2"))
	_saat(20000 + 2500)
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("[%s] bekliyor olayı: balon + kat bağlantısı" % v, pz.balon_kayit.size() >= 1 and String(pz.balon_kayit[0]["mid"]) == "m2")
	_saat(20000 + 10500)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("[%s] bekliyor rozeti kalıcı (m2)" % v, pz.rozet_kayit.has("m2"))
	og.kayitlar.clear()
	OlayGorsel.sahte_ms = -1
	# --- karma: hover ile açılma / kapanma
	if v == "kapali":
		await _karma_hover()
	else:
		var kk: Dictionary = pz._katlar[0]
		var ph := _kat_noktasi(kk)
		app.fare_hareket(ph)
		await _bekle(0.5)
		_kontrol("[%s] hover cepheyi açmıyor (açıklık %.2f)" % [v, pz.aciklik(String(kk["key"]))], pz.aciklik(String(kk["key"])) < 0.01)
		app.fare_hareket(Vector2(-50, -50))
	# --- çokgen (şeffaflık)
	await _poli_kontrol(v)
	# --- boşta çizim sıklığı
	var sayac := [0]
	var bag := func(): sayac[0] += 1
	pz._ovr.draw.connect(bag)
	await _bekle(2.0)
	pz._ovr.draw.disconnect(bag)
	var fps: float = float(sayac[0]) / 2.0
	_kontrol("[%s] boşta yazı katmanı çizimi %.1f/sn ≤ 6 (süs ≤ 5 fps), hızlı mod kapalı (%d)" % [v, fps, app._hizli_say], fps <= 6.0 and app._hizli_say == 0)
	# --- okunurluk girdisi: hover'lı hâl
	var kh: Dictionary = pz._katlar[0]
	app.fare_hareket(_kat_noktasi(kh))
	await _bekle(0.5)
	await _topla("%s hover" % v, _plaza_cizim())
	app.fare_hareket(Vector2(-50, -50))
	await _bekle(0.4)

func _karma_hover() -> void:
	var pz = app._plaza
	var k1: Dictionary = pz._katlar[0]
	var k2: Dictionary = pz._katlar[1]
	var key1 := String(k1["key"])
	var key2 := String(k2["key"])
	_kontrol("[kapali] başta tüm cepheler kapalı", pz.aciklik(key1) < 0.01 and pz.aciklik(key2) < 0.01 and (k1["cephe"] as Node3D).visible)
	var p1 := _kat_noktasi(k1)
	var hz0: int = app._hizli_say
	var t0 := Time.get_ticks_msec()
	app.fare_hareket(p1)
	await _kare(1)
	_kontrol("[kapali] hover başlayınca animasyon sürüyor + hızlı mod açık", pz.acik_anim_surer() and app._hizli_say == hz0 + 1)
	while pz.aciklik(key1) < 0.99 and Time.get_ticks_msec() - t0 < 3000:
		await _kare(1)
	var dt := Time.get_ticks_msec() - t0
	_not("[kapali] açılma süresi (ms)", dt)
	_kontrol("[kapali] hover ile kat açıldı (açıklık %.2f), süre %d ms ≈ 250 (150..550)" % [pz.aciklik(key1), dt], pz.aciklik(key1) >= 0.99 and dt >= 150 and dt <= 550)
	await _kare(3)
	_kontrol("[kapali] açık katın cephesi gizli, öteki katlar kapalı, hızlı mod kapandı", not (k1["cephe"] as Node3D).visible and pz.aciklik(key2) < 0.01 and (k2["cephe"] as Node3D).visible and app._hizli_say == hz0 and not pz.acik_anim_surer())
	# açık katta kişi tıklanabilir
	var kisi_ok := false
	for e in k1["kisiler"]:
		var r: Rect2 = e["rect"]
		if r.size.x > 0.0 and String(pz.hedef_at(r.get_center()).get("tip", "")) == "kisi":
			kisi_ok = true
	_kontrol("[kapali] açık katta kişiler isabet alıyor", kisi_ok)
	_kaydet_img(_plaza_img(), "test_kapali_acik")
	await _poli_kontrol("kapali-açık")
	# başka kata geç: biri kapanır, öteki açılır
	var p2 := _kat_noktasi(k2)
	app.fare_hareket(p2)
	var t1 := Time.get_ticks_msec()
	while (pz.aciklik(key2) < 0.99 or pz.aciklik(key1) > 0.01) and Time.get_ticks_msec() - t1 < 3000:
		await _kare(1)
	_kontrol("[kapali] başka kata geçince eskisi kapandı (%.2f), yenisi açıldı (%.2f)" % [pz.aciklik(key1), pz.aciklik(key2)], pz.aciklik(key1) < 0.01 and pz.aciklik(key2) >= 0.99 and (k1["cephe"] as Node3D).visible)
	# fare çıkınca kapanır
	var t2 := Time.get_ticks_msec()
	app.fare_hareket(Vector2(-50, -50))
	while pz.aciklik(key2) > 0.01 and Time.get_ticks_msec() - t2 < 3000:
		await _kare(1)
	var dc := Time.get_ticks_msec() - t2
	_kontrol("[kapali] fare çıkınca kapandı (%d ms)" % dc, pz.aciklik(key2) < 0.01 and dc <= 550)
	# açıkken veri turu (kur) açıklığı korur: aynı katta hover sürerken sahne yeniden kurulsa da cephe kapanıp açılmaz
	app.fare_hareket(p1)
	var t3 := Time.get_ticks_msec()
	while pz.aciklik(key1) < 0.99 and Time.get_ticks_msec() - t3 < 3000:
		await _kare(1)
	var yeni := taban.duplicate(true)
	for f in yeni["floors"]:
		if String(f["key"]) == key1:
			for m in f["managers"]:
				m["ad"] = "Yeniad"
				m["state"] = "idle" if String(m["state"]) == "working" else "working"
	_ver(yeni)
	await _bekle(0.3)
	_kontrol("[kapali] veri turunda sahne yeniden kurulsa da hover'lı kat açık kalıyor (%.2f)" % pz.aciklik(key1), pz.aciklik(key1) >= 0.99)
	app.fare_hareket(Vector2(-50, -50))
	await _bekle(0.6)
	_ver(taban.duplicate(true))
	await _bekle(0.5)

# ---------------------------------------------------------------- çokgen
func _poli_kontrol(ad: String) -> void:
	app._poli_iste()
	await _kare(8)
	var img := _plaza_img()
	var poli: PackedVector2Array = app._poli
	var kendi := Poligon.hull(img, 4, 0.06)
	var top := 0
	var dis := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				top += 1
				if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poli):
					dis += 1
	var oran := float(_poli_alan(poli)) / float(maxi(top * 4, 1))
	_not("[%s] çokgen: nokta %d, opak örnek %d, dışarıda %d, alan/opak %.2f, kendi hull %d nokta" % [ad, poli.size(), top, dis, oran, kendi.size()], 0)
	_kontrol("[%s] şeffaflık çokgeni: uygulananın dışında opak piksel yok (%d/%d), alan/opak %.2f ≤ 1,45" % [ad, dis, top, oran], poli.size() >= 3 and top > 1000 and float(dis) / float(maxi(top, 1)) <= 0.004 and oran <= 1.45)

# ---------------------------------------------------------------- kapalı bina: pencere durumları, gece, yoğun
func _bolum_kapali_ozel() -> void:
	print("== kapalı bina özel")
	app.plaza_gorunum_ayarla("kapali")
	_saat_ayarla(13.5)
	app.yogunluk_zorla("", false)
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	var pz = app._plaza
	var img := _plaza_img()
	var durum := {}
	for k in pz._katlar:
		var ds := ""
		for pd in k["pen_d"]:
			if not ds.contains(String(pd["d"])):
				ds += String(pd["d"])
		durum[String(k["ad"])] = ds
	_not("pencere durumları (kat -> durum harfleri; c çalışan b bekliyor l loş k karanlık)", durum)
	_kontrol("kapalı: Fluff Frenzy (çalışan + bekleyen) hem sarı hem kehribar, MarketSuite sarı, Uğrak karanlık", String(durum.get("Fluff Frenzy", "")).contains("c") and String(durum.get("Fluff Frenzy", "")).contains("b") and String(durum.get("MarketSuite", "")).contains("c") and not String(durum.get("MarketSuite", "")).contains("b") and String(durum.get("Uğrak", "")) == "k")
	# piksel örnekleri (pencerenin sol-üst köşesine yakın: silüet/monitör yok)
	var ornek_c := Color(0, 0, 0)
	var ornek_b := Color(0, 0, 0)
	var ornek_k := Color(0, 0, 0)
	var bulundu := {"c": false, "b": false, "k": false}
	for k in pz._katlar:
		for i in (k["pen_d"] as Array).size():
			var d := String(k["pen_d"][i]["d"])
			if bool(k["pen_d"][i]["sil"]) or bulundu.get(d, true):
				continue
			var q: PackedVector2Array = k["pen"][i]
			var pxl := _piksel(img, _quad_nokta(q, 0.2, 0.7))
			bulundu[d] = true
			if d == "c":
				ornek_c = pxl
			elif d == "b":
				ornek_b = pxl
			else:
				ornek_k = pxl
	_not("pencere piksel örnekleri bulundu", bulundu)
	_kontrol("kapalı: çalışan pencere sıcak sarı (uzaklık %.2f)" % _uzak(ornek_c, PlazaP.pen_renk("c", 0.0, 0)), bulundu["c"] and _uzak(ornek_c, PlazaP.pen_renk("c", 0.0, 0)) < 0.12)
	_kontrol("kapalı: karanlık pencere koyu mavi (uzaklık %.2f)" % _uzak(ornek_k, PlazaP.pen_renk("k", 0.0, 0)), bulundu["k"] and _uzak(ornek_k, PlazaP.pen_renk("k", 0.0, 0)) < 0.12)
	if bulundu["b"]:
		_kontrol("kapalı: bekleyen pencere kehribar (uzaklık %.2f)" % _uzak(ornek_b, PlazaP.pen_renk("b", 0.0, 0)), _uzak(ornek_b, PlazaP.pen_renk("b", 0.0, 0)) < 0.12)
	# silüet + monitör
	var sil_say := 0
	var mon_say := 0
	for k in pz._katlar:
		for pd in k["pen_d"]:
			if bool(pd["sil"]):
				sil_say += 1
			if bool(pd["mon"]):
				mon_say += 1
	_kontrol("kapalı: pencerelerde silüet (%d) ve monitör parıltısı (%d, 3B çocuk: %d)" % [sil_say, mon_say, pz._mon.size()], sil_say >= 3 and mon_say >= 2 and pz._mon.size() == mon_say)
	var mavi_say := 0
	for k in pz._katlar:
		for i in (k["pen_d"] as Array).size():
			if bool(k["pen_d"][i]["mon"]):
				var en_mavi := -1.0
				for u in range(1, 20):
					for vv in range(4, 15):
						var pm := _piksel(img, _quad_nokta(k["pen"][i], u / 20.0, vv / 20.0))
						en_mavi = maxf(en_mavi, pm.b - pm.r)
				_not("mavi farkı (b-r)", snappedf(en_mavi, 0.01))
				if en_mavi > 0.05:
					mavi_say += 1
	_kontrol("kapalı: monitör olan pencerelerde soluk mavi parıltı görüntüde (%d/%d)" % [mavi_say, mon_say], mavi_say >= maxi(1, mon_say - 1))
	# monitör titreşimi ≤ 5 fps: iki ardışık ilerle'de malzeme değişir
	var m0 = pz._mon[0]["mi"].material_override
	pz.ilerle(0)
	var ma = pz._mon[0]["mi"].material_override
	pz.ilerle(3)
	var mb = pz._mon[0]["mi"].material_override
	_kontrol("kapalı: monitör parıltısı titreşiyor (ilerle 0 -> 3 malzeme farklı)", ma != mb)
	# gece
	_saat_ayarla(23.5)
	app.yogunluk_zorla("normal", true)
	await _bekle(0.8)
	var gimg := _plaza_img()
	_kontrol("kapalı + gece: 3B gece oranı yüksek (%.2f)" % pz._gece, pz._gece > 0.5)
	var gk := Color(0, 0, 0)
	var gc := Color(0, 0, 0)
	var gk_ok := false
	var gc_ok := false
	for k in pz._katlar:
		for i in (k["pen_d"] as Array).size():
			var d := String(k["pen_d"][i]["d"])
			var pxl := _piksel(gimg, _quad_nokta(k["pen"][i], 0.2, 0.7))
			if d == "k" and not gk_ok:
				gk = pxl
				gk_ok = true
			if d == "c" and not bool(k["pen_d"][i]["sil"]) and not gc_ok:
				gc = pxl
				gc_ok = true
	var gk_ref := PlazaP.pen_renk("k", 1.0, 0)
	var lum := func(c: Color) -> float: return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	_kontrol("kapalı + gece: boş pencere karanlık (uzaklık %.2f), çalışan pencere parlak (parlaklık %.2f > %.2f)" % [_uzak(gk, gk_ref), lum.call(gc), lum.call(gk) + 0.4], (not gk_ok or _uzak(gk, gk_ref) < 0.15) and gc_ok and lum.call(gc) > lum.call(gk) + 0.4)
	_kaydet_img(gimg, "test_kapali_gece")
	# yoğun: BUSY! neonu ve anten
	_saat_ayarla(13.5)
	app.yogunluk_zorla("haldir", false, 7)
	pz.animasyon = false
	pz.ilerle(0)
	await _bekle(0.6)
	await _topla("kapali haldır", _plaza_cizim())
	_kontrol("kapalı + haldır huldur: BUSY! neonu çiziliyor", _yazi_icerir("BUSY!"))
	_kaydet_img(_plaza_img(), "test_kapali_haldir")
	pz.animasyon = true
	app.yogunluk_zorla("", false)
	await _bekle(0.5)

# ---------------------------------------------------------------- v8 QA: Geri düğmesi / plaka artığı, balon / lobi tabelası
func _bolum_geri_balon() -> void:
	print("== Geri düğmesi / balon")
	app.plaza_gorunum_ayarla("kesit")
	_ver(taban.duplicate(true))
	await _bekle(0.6)
	app.puantaj_ac()
	await _gecis_bekle()
	await _bekle(0.4)
	_kontrol("pano: plaza yazı katmanı gizli (plaka artığı yok)", app.gorunum == "puantaj" and not app._plaza._ovr.visible)
	await _topla("pano geri", [app._ust])
	_kontrol("pano: 'Geri' düğmesi çiziliyor (yazı kaydı)", _yazi_icerir("Geri"))
	# düğmenin hemen sağındaki 6 px şerit (artık plaka olsaydı burada görünürdü) pano başlığının dışında kalmalı: ovr gizli = 2B plaka yok
	_kontrol("pano: Geri çevresinde plaza plakası yazısı kaydı yok", not _yazi_icerir("Fluff") and not _yazi_icerir("MarketSuite"))
	app.geri()
	await _gecis_bekle()
	_kontrol("pano kapanınca plaza yazı katmanı geri geldi", app.gorunum == "plaza" and app._plaza._ovr.visible)
	app.kariyer_ac("Ada", "isci")
	await _gecis_bekle()
	await _bekle(0.3)
	_kontrol("kariyer (plazadan): plaza yazı katmanı gizli", app.gorunum == "kariyer" and not app._plaza._ovr.visible)
	await _topla("kariyer geri", [app._ust])
	_kontrol("kariyer: Geri çevresinde plaza plakası yazısı yok", not _yazi_icerir("Fluff") and not _yazi_icerir("MarketSuite"))
	app.geri()
	await _gecis_bekle()
	_kontrol("kariyer kapanınca yazı katmanı geri geldi", app._plaza._ovr.visible)
	# balon / lobi: lobiye bitişik kat için balon (alt kat)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _bekle(0.5)
		var pz = app._plaza
		var og: OlayGorsel = app.olay_gorsel
		og.kayitlar.clear()
		var en_alt: Dictionary = pz._katlar[0]
		var mid := ""
		for e in en_alt["kisiler"]:
			mid = String(e["kd"]["mid"])
			break
		if mid == "":
			continue
		_saat(0)
		app._olay_dagit(_olay("bekliyor", mid))
		_saat(2500)
		pz._ovr.queue_redraw()
		await _kare(4)
		var bk: Array = pz.balon_kayit
		var cakisma := false
		for b in bk:
			if pz._lobi_blok.size.x > 0.0 and (b["rect"] as Rect2).intersects(pz._lobi_blok):
				cakisma = true
		_kontrol("[%s] en alt kat balonu lobi/Puantaj tabelasını örtmüyor (balon %d, tabela %s)" % [v, bk.size(), str(pz._lobi_blok)], bk.size() >= 1 and not cakisma and pz._lobi_blok.size.x > 0.0)
		og.kayitlar.clear()
	OlayGorsel.sahte_ms = -1
	app.plaza_gorunum_ayarla("kesit")

# ---------------------------------------------------------------- karşılaştırma görüntüleri
func _goruntu_al(v: String, ad: String, acik_kat := false) -> Image:
	app.plaza_gorunum_ayarla(v)
	await _bekle(0.7)
	var pz = app._plaza
	if acik_kat:
		var en: Dictionary = {}
		var en_n := -1
		for k in pz._katlar:
			var n := (k["kisiler"] as Array).size()
			if n > en_n and _kat_noktasi(k).x >= 0:
				en_n = n
				en = k
		var p := _kat_noktasi(en)
		app.fare_hareket(p)
		var t0 := Time.get_ticks_msec()
		while pz.aciklik(String(en["key"])) < 0.99 and Time.get_ticks_msec() - t0 < 3000:
			await _kare(1)
		await _bekle(0.4)
		app._hedef = {}   # yalnız görüntü için: hover bilgi kartı açık katı örtmesin (plaza hover durumu değişmez)
		app._ust.queue_redraw()
		await _kare(3)
	else:
		app.fare_hareket(Vector2(-50, -50))
		await _bekle(0.4)
	var img := _plaza_img()
	_kaydet_img(img, ad)
	if acik_kat:
		app.fare_hareket(Vector2(-50, -50))
		await _bekle(0.6)
	return img

func _bolum_ekranlar() -> void:
	print("== görüntüler (%s)" % ("fikstür" if ornek else "gerçek veri"))
	if not ornek:
		var ok := Okuyucu.new()
		app.veri_kaynagi = func() -> Dictionary: return ok.tara()
		app._tara()
		await _bekle(1.5)
		_kontrol("gerçek veri: %d kat okundu, plaza kurulu" % (app._veri.get("floors", []) as Array).size(), app._plaza != null and app._plaza.kat_sayisi() >= 1)
	else:
		_ver(taban.duplicate(true))
	_saat_ayarla(13.5)
	app.yogunluk_zorla("", false)
	OlayGorsel.sahte_ms = -1
	app.olay_gorsel.kayitlar.clear()
	await _bekle(0.6)
	# gerçek/fikstür veriyle her görünümde kat tıklaması + çokgen
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _bekle(0.6)
		var pz = app._plaza
		var acilan := 0
		var dogru := 0
		for k in pz._katlar:
			var p := _kat_noktasi(k)
			if p.x < 0:
				continue
			app.fare_hareket(p)
			await _kare(2)
			app.fare_tikla(p, MOUSE_BUTTON_LEFT)
			await _gecis_bekle()
			acilan += 1
			if app.gorunum == "ofis" and app._kat_key == String(k["key"]) and String(app._ofis.floor_d.get("name", "")) == String(k["ad"]):
				dogru += 1
			app.geri()
			await _gecis_bekle()
			app.fare_hareket(Vector2(-50, -50))
			await _kare(2)
		_kontrol("[%s] veri (%s): kat tıklaması %d/%d doğru kat" % [v, "fikstür" if ornek else "gerçek", dogru, acilan], acilan >= 1 and dogru == acilan)
		await _poli_kontrol("%s gerçek-veri" % v)
		await _topla("%s gerçek" % v, _plaza_cizim())
	await _goruntu_al("kapali", "kapali_gunduz")
	await _goruntu_al("kapali", "hover_acik", true)
	# gece
	app.plaza_gorunum_ayarla("kapali")
	_saat_ayarla(23.5)
	app.yogunluk_zorla("normal", true)
	await _bekle(0.9)
	_kaydet_img(_plaza_img(), "kapali_gece")
	# yoğun
	_saat_ayarla(13.5)
	app.yogunluk_zorla("haldir", false, 8)
	var pz2 = app._plaza
	pz2.animasyon = false
	pz2.ilerle(0)
	await _bekle(0.8)
	_kaydet_img(_plaza_img(), "kapali_haldir")
	pz2.animasyon = true
	app.yogunluk_zorla("", false)
	await _bekle(0.6)
	await _golge_yakin()
	app.plaza_gorunum_ayarla("kapali")
	await _bekle(0.4)
	_kontrol("görüntüler yazıldı: 5 dosya (kapali_gunduz, kapali_gece, kapali_haldir, hover_acik, golge_yakin)", FileAccess.file_exists(_yol("kapali_gunduz")) and FileAccess.file_exists(_yol("kapali_gece")) and FileAccess.file_exists(_yol("kapali_haldir")) and FileAccess.file_exists(_yol("hover_acik")) and FileAccess.file_exists(_yol("golge_yakin")))

## Bir pencerenin 4x nearest büyütülmüş kesiti (en kalabalık, monitörlü pencere).
func _golge_yakin() -> void:
	app.plaza_gorunum_ayarla("kapali")
	app.fare_hareket(Vector2(-50, -50))
	await _bekle(0.6)
	var pz = app._plaza
	var en := Vector2i(-1, -1)
	var en_p := -1
	for ki in pz._katlar.size():
		var k: Dictionary = pz._katlar[ki]
		for i in (k["pen_d"] as Array).size():
			var pd: Dictionary = k["pen_d"][i]
			var p := (pd["kisiler"] as Array).size() * 10 + (5 if bool(pd["mon"]) else 0) - (20 if i >= 4 else 0)   # sağdaki pencereler rozet plakalarıyla çakışır
			if p > en_p:
				en_p = p
				en = Vector2i(ki, i)
	if en.x < 0:
		_kontrol("gölge yakın: pencere bulundu", false)
		return
	var q: PackedVector2Array = pz._katlar[en.x]["pen"][en.y]
	var r := Rect2(q[0], Vector2.ZERO)
	for pt in q:
		r = r.expand(pt)
	r = r.grow(4.0)
	var img := _plaza_img()
	var kes := img.get_region(Rect2i(Vector2i(int(r.position.x), int(r.position.y)), Vector2i(int(r.size.x), int(r.size.y))))
	kes.resize(kes.get_width() * 4, kes.get_height() * 4, Image.INTERPOLATE_NEAREST)
	_kaydet_img(kes, "golge_yakin")
	_not("gölge yakın: pencere (kat %d, pen %d), boyut" % [en.x, en.y], kes.get_size())


## Üç görüntüyü yan yana, başlıklarla, açık zeminde tek görüntüye birleştirir.
func _karsilastirma(imgs: Array, basliklar: Array) -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(3 * 420 + 4 * 20, 660 + 70)
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var bg := ColorRect.new()
	bg.color = Color("a9bbd6")
	bg.size = Vector2(sv.size)
	sv.add_child(bg)
	for i in 3:
		var x := 20 + i * 440
		var pano := ColorRect.new()
		pano.color = Color("c9d6ea")
		pano.position = Vector2(x - 6, 50)
		pano.size = Vector2(432, 672)
		sv.add_child(pano)
		var tr := TextureRect.new()
		tr.texture = ImageTexture.create_from_image(imgs[i])
		tr.position = Vector2(x, 56)
		tr.size = Vector2(420, 660)
		tr.stretch_mode = TextureRect.STRETCH_KEEP
		sv.add_child(tr)
		var l := Label.new()
		l.text = basliklar[i]
		l.position = Vector2(x, 12)
		l.add_theme_font_override("font", Yazi.font())
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_color", Color("1c2440"))
		sv.add_child(l)
	await _kare(4)
	var out := sv.get_texture().get_image()
	_kaydet_img(out, "plaza_karsilastirma")
	sv.queue_free()

# ---------------------------------------------------------------- okunurluk
func _bolum_okunurluk() -> void:
	var kal := 0
	var min_px := 99
	var min_oran := 99.0
	for key in tum:
		var k: Dictionary = tum[key]
		var o := Yazi.oran(k["fg"], k["bg"])
		min_px = mini(min_px, int(k["px"]))
		min_oran = minf(min_oran, o)
		if int(k["px"]) < 11 or o < 4.5:
			kal += 1
			print("  OKUNURLUK KUSURU: '", k["m"], "' ", k["px"], "px kontrast ", snappedf(o, 0.01), " ", k["nerede"])
	_kontrol("okunurluk (3 görünüm): %d yazı stili, en küçük %d px (≥ 11), en düşük kontrast %.2f (≥ 4,5)" % [tum.size(), min_px, min_oran], kal == 0 and tum.size() >= 8)

# ---------------------------------------------------------------- v9d: ayar geçişi (karma -> kapali, v9 varsayılanı kesit -> kapali tek seferlik)
func _bolum_gecis() -> void:
	var yol: String = app._ayar_yol
	var eski := FileAccess.get_file_as_string(yol)
	var eski_pg: String = app.plaza_gorunum
	var eski_sec: bool = app.pg_secildi
	OS.set_environment("OFIS_MOD_DOSYA", "1")
	var dene := func(icerik: String) -> String:
		var f := FileAccess.open(yol, FileAccess.WRITE)
		f.store_string(icerik)
		f = null
		app.plaza_gorunum = "xx"
		app.pg_secildi = false
		app._ayar_yukle()
		return String(app.plaza_gorunum)
	_kontrol("ayar geçişi: eski dosya 'karma' -> kapali", dene.call("{\"plaza_gorunum\":\"karma\",\"surum\":9}") == "kapali")
	_kontrol("ayar geçişi: v9 varsayılanı 'kesit' (bayrak yok) -> kapali", dene.call("{\"plaza_gorunum\":\"kesit\",\"surum\":9}") == "kapali")
	_kontrol("ayar geçişi: kullanıcı kesiti kendisi seçtiyse (pg_secildi) kesit kalır", dene.call("{\"plaza_gorunum\":\"kesit\",\"pg_secildi\":true,\"surum\":9}") == "kesit")
	_kontrol("ayar geçişi: kapali seçimi korunur", dene.call("{\"plaza_gorunum\":\"kapali\",\"pg_secildi\":true,\"surum\":9}") == "kapali")
	OS.set_environment("OFIS_MOD_DOSYA", "")
	var f2 := FileAccess.open(yol, FileAccess.WRITE)
	f2.store_string(eski)
	f2 = null
	app.plaza_gorunum = eski_pg
	app.pg_secildi = eski_sec

# ---------------------------------------------------------------- v9d: buzlu cam gölgeleri
func _golge_imza(pz) -> String:
	var s := ""
	for w in pz._golge:
		for fg in w["fig"]:
			s += str(fg["f"])
		s += "v" if (w["yuru"] as Node3D).visible else "-"
		s += "|"
	return s

func _golge_say(pz) -> Vector2i:
	var f := 0
	for w in pz._golge:
		f += (w["fig"] as Array).size()
	return Vector2i(pz._golge.size(), f)

func _bolum_golge() -> void:
	print("== gölgeler")
	app.plaza_gorunum_ayarla("kapali")
	_saat_ayarla(13.5)
	app.yogunluk_zorla("normal", false)
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	app.fare_hareket(Vector2(-50, -50))
	await _bekle(0.4)
	var pz = app._plaza
	var say := _golge_say(pz)
	var en_cok := 0
	var kisiler_toplam := 0
	for k in pz._katlar:
		for pd in k["pen_d"]:
			en_cok = maxi(en_cok, (pd["kisiler"] as Array).size())
			kisiler_toplam += (pd["kisiler"] as Array).size()
	_kontrol("gölge: %d pencerede %d figür, pencere başına en çok %d (≤ 2), en az 3 figür" % [say.x, say.y, en_cok], say.y >= 3 and en_cok <= 2 and say.y == kisiler_toplam)
	# gerçek kişi sayısı: çalışan + bekleyen + biten kişi sayısı (üst sınır 12 / kat) yansır
	var beklenen := 0
	for k in pz._katlar:
		var f: Dictionary = {}
		for ff in pz.model.get("floors", []):
			if String(ff.get("key", "")) == String(k["key"]):
				f = ff
		var n := 0
		for e in pz._kisiler(f):
			if bool(e.get("bekle", false)) or String(e.get("durum", "")) == "working" or String(e.get("durum", "")) == "delegating" or bool(e.get("done", false)):
				n += 1
		beklenen += mini(n, 12)
	_kontrol("gölge: figür sayısı gerçek kişi sayısıyla uyumlu (%d = %d)" % [say.y, beklenen], say.y == beklenen)
	# renk: kahverengi/turuncu tonlu (siyah değil), yarı saydam
	var img := _plaza_img()
	var en_koyu := 1.0
	var koyu_renk := Color(0, 0, 0)
	for k in pz._katlar:
		for i in (k["pen_d"] as Array).size():
			if bool(k["pen_d"][i]["sil"]):
				for u in [0.2, 0.35, 0.5, 0.65, 0.8]:
					for vv in [0.15, 0.3, 0.45, 0.6, 0.75]:
						var nk := _quad_nokta(k["pen"][i], u, vv)
						var plakada := false   # v10a: kat plakası rozetleri (koyu zeminli) cephe örneğini örtebilir: örnek dışı
						for pkk in pz.plaka_kayit:
							for prr in pkk["rects"]:
								if (prr as Rect2).grow(3.0).has_point(nk):
									plakada = true
						if plakada:
							continue
						var pc := _piksel(img, _quad_nokta(k["pen"][i], u, vv))
						var lm := 0.299 * pc.r + 0.587 * pc.g + 0.114 * pc.b
						if lm < en_koyu:
							en_koyu = lm
							koyu_renk = pc
	_not("gölge en koyu piksel", koyu_renk)
	_kontrol("gölge: en koyu piksel siyah değil (parlaklık %.2f, 0.18..0.55) ve sıcak kahve (r %.2f > b %.2f + 0.05)" % [en_koyu, koyu_renk.r, koyu_renk.b], en_koyu >= 0.18 and en_koyu <= 0.55 and koyu_renk.r > koyu_renk.b + 0.05)
	# hareket: ilerle(n) pozları değiştirir, ara sıra yürüyen geçer
	pz.animasyon = false
	var imzalar := {}
	var yuru_gorundu := false
	var gorunen_yuru := 0
	for n in range(0, 160):
		pz.ilerle(n)
		imzalar[_golge_imza(pz)] = true
		var bu := 0
		for w in pz._golge:
			if (w["yuru"] as Node3D).visible:
				bu += 1
		gorunen_yuru = maxi(gorunen_yuru, bu)
		yuru_gorundu = yuru_gorundu or bu > 0
	_kontrol("gölge hareketi: 160 tıkta %d farklı görünüm, pencere önünden yürüyen geçti (aynı anda en çok %d)" % [imzalar.size(), gorunen_yuru], imzalar.size() >= 8 and yuru_gorundu and gorunen_yuru <= maxi(2, say.x / 2))
	# ≤ 5 fps: tık başına en çok bir adım; normal seviyede poz 3 tıkta bir (1,7 fps)
	pz.ilerle(30)
	var i0 := _golge_imza(pz)
	pz.ilerle(33)
	var i2 := _golge_imza(pz)
	_kontrol("gölge hızı: n=30 -> 33 poz değişti (normal: 3 tıkta bir)", i0 != i2)
	pz.animasyon = true
	# seviye: sakin tek tük, haldır huldur kalabalık ve hızlı
	app.yogunluk_zorla("sakin", false)
	await _bekle(0.7)
	var s_sakin := _golge_say(app._plaza)
	var sakin_ok := true
	for k in app._plaza._katlar:
		var kt := 0
		for pd in k["pen_d"]:
			kt += (pd["kisiler"] as Array).size()
		if kt > 2:
			sakin_ok = false
	app.yogunluk_zorla("haldir", false, 8)
	await _bekle(0.7)
	var s_hald := _golge_say(app._plaza)
	_kontrol("gölge seviyeleri: sakin %d ≤ normal %d < haldır huldur %d figür, sakin katta ≤ 2 gölge" % [s_sakin.y, say.y, s_hald.y], s_sakin.y <= say.y and s_hald.y > say.y and sakin_ok)
	var hs: Vector3i = PlazaP.gol_hiz("sakin")
	var hn: Vector3i = PlazaP.gol_hiz("normal")
	var hy: Vector3i = PlazaP.gol_hiz("yogun")
	var hh: Vector3i = PlazaP.gol_hiz("haldir")
	_kontrol("gölge seviyeleri: poz bölen %d ≥ %d ≥ %d ≥ %d ≥ 1 (≤ 5 fps), yürüyüş aralığı kısalıyor (%d > %d > %d > %d)" % [hs.x, hn.x, hy.x, hh.x, hs.z, hn.z, hy.z, hh.z], hs.x >= hn.x and hn.x >= hy.x and hy.x >= hh.x and hh.x >= 1 and hs.z > hn.z and hn.z > hy.z and hy.z > hh.z)
	app.yogunluk_zorla("", false)
	await _bekle(0.5)
	# bekleyen kişilerde kaşıma / bekleme pozu
	var bek_say := 0
	for w in app._plaza._golge:
		for fg in w["fig"]:
			if String(fg["poz"]).ends_with("_kasi"):
				bek_say += 1
	_kontrol("gölge: bekleyen kişilerde kafa kaşıma/bekleme pozu var (%d)" % bek_say, bek_say >= 1)
	# kapalı kat: 3B kişiler gizli
	var k0: Dictionary = app._plaza._katlar[0]
	var gizli_ok := true
	for e in k0["kisiler"]:
		if e["node"] != null and (e["node"] as Node3D).visible:
			gizli_ok = false
	_kontrol("kapalı kat: 3B kişiler gizli (çizim maliyeti yok)", gizli_ok)

# ---------------------------------------------------------------- v9d: gece "z" kuralı (en çok 1, çalışanda asla)
func _bolum_z() -> void:
	print("== gece z")
	_saat_ayarla(23.5)
	app.yogunluk_zorla("normal", true)
	for v in GORUNUMLER:
		app.plaza_gorunum_ayarla(v)
		await _bekle(0.7)
		var pz = app._plaza
		var en_cok := 0
		var toplam := 0
		for i in 12:
			pz._tick = i * 12
			pz._ovr.queue_redraw()
			await _kare(2)
			en_cok = maxi(en_cok, int(pz.z_cizilen))
			toplam += int(pz.z_cizilen)
		_kontrol("[%s] gece: aynı anda en çok 1 'z' (en çok %d, görülen %d/12 çizim)" % [v, en_cok, toplam], en_cok <= 1 and (toplam >= 1 or v == "kapali"))   # kapalıda kişiler görünmez: z yok
	_saat_ayarla(13.5)
	app.yogunluk_zorla("", false)
	await _bekle(0.4)
