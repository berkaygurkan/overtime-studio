extends SceneTree
## Overtime v8b testi: olay anı görünür (TASARIM_V8B_OLAY_GORSELI.md "Kabul ölçütleri") + tepsi/geri dönüş sağlamlaştırma.
## YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_bildirim_olay.gd -Zaman 240
##   powershell -NoProfile -File tools\calistir_v3.ps1 -Ornek 0 -Betik res://tools/ekran_bildirim_olay.gd -Zaman 240
## Olaylar test kancasıyla (app._olay_dagit) zorlanır; süreler sahte saatle (OlayGorsel.sahte_ms). Veri iki modda da fikstürden (deterministik);
## -Ornek 0: gerçek oturum verisiyle bir tarama + çizim denemesi eklenir. Çıktı: shots/v8b_*.png
## Not: açılışta uygulama bildirim modunda başlar (OFIS_MOD=bildirim): tepsi / hap / "Parent node is busy" kontrolü önce yapılır.

const T0 := 1000000
const AMBER := Color("f5b83d")
const YESIL := Color("4cc38a")
const MOR := Color("a78bfa")

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var tum := {}
var _kayit: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/v8b_%s.png" % ad)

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

## Fikstür: m2 (Fluff Frenzy) waiting, m3 (MarketSuite) waiting, m1 (Fluff Frenzy) boşta + bitmiş; ilk veri tabandır (olay üretmez).
func _veri_v8b() -> Dictionary:
	var d := taban.duplicate(true)
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == "m3":
				m["state"] = "waiting"
				m["soru"] = "Bu paneli yayına alalım mı?"
				m["recap"] = ""
				m["workers"] = []
			elif String(m["id"]) == "m1":
				m["state"] = "idle"
				m["recap"] = "Silah sistemi tamamlandı. Başka iş yok."
				m["current_step"] = ""
				m["plan_done"] = 0
				m["plan_total"] = 0
				for w in m["workers"]:
					w["state"] = "done"
	return d

func _olay(tur: String, mid: String) -> Dictionary:
	var m: Dictionary = app._mudur_bul(mid)
	return app._olaylar._bilgi(tur, m, app._kat_adi_of(mid), mid)

func _plaza_img() -> Image:
	return root.get_viewport().get_texture().get_image()

func _serit_img() -> Image:
	return app._serit.pencere.get_texture().get_image()

## r içinde rengin baskın olduğu piksellerin oranı.
func _oran(img: Image, r: Rect2, c: Color, esik := 0.2) -> float:
	var x0 := clampi(int(r.position.x), 0, img.get_width() - 1)
	var y0 := clampi(int(r.position.y), 0, img.get_height() - 1)
	var x1 := clampi(int(r.end.x), 0, img.get_width())
	var y1 := clampi(int(r.end.y), 0, img.get_height())
	var n := 0
	var top := 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			top += 1
			var p := img.get_pixel(x, y)
			if p.a > 0.5 and Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length() < esik:
				n += 1
	return float(n) / float(maxi(top, 1))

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
			if px.a > 0.5 and Vector3(px.r - c.r, px.g - c.g, px.b - c.b).length() < esik:
				n += 1
	return float(n) / float(maxi(top, 1))

func _uzak(p: Color, c: Color) -> float:
	return Vector3(p.r - c.r, p.g - c.g, p.b - c.b).length()

## Yazı kaydı topla (okunurluk): ad ile çalıştır, yeniden çizim zorla.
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

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")   # v9d: varsayilan kapali; bu test kesit gorunumunu varsayar
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	OS.set_environment("OFIS_MOD", "bildirim")   # açılış bildirim modunda (hap + tepsi kontrolü)
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.2)
	await _bolum_tepsi()
	await _hazirla()
	await _bolum_plaza()
	await _bolum_kart_geri_donus()
	await _bolum_ofis()
	await _bolum_serit()
	await _bolum_bildirim_kart()
	await _bolum_performans()
	if not ornek:
		await _bolum_gercek_veri()
	_bolum_okunurluk()
	OlayGorsel.sahte_ms = -1
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- tepsi / geri dönüş
func _bolum_tepsi() -> void:
	var gy: GeriYol = app._geri_yol
	_kontrol("açılış: bildirim modunda başladı", app.mod == "bildirim")
	_kontrol("tepsi açılış: dönüş hapı görünür (hap_say %d, pencere %s)" % [gy.hap_say, str(gy.hap_pencere != null)], gy.hap_say >= 1 and gy.hap_pencere != null and gy.hap_pencere.visible)
	var b0: int = app.one_getir_say
	app._tepsi._secildi(0)
	_kontrol("tepsi: _secildi(0) hemen uygulamaz (call_deferred)", app.mod == "bildirim")
	await _bekle(0.8)
	var ws := DisplayServer.window_get_size()
	_kontrol("tepsi: bildirim modundan Plaza -> mod plaza, pencere %dx%d görünür" % [ws.x, ws.y], app.mod == "plaza" and ws.x >= 400 and ws.y >= 600 and app._plaza != null)
	_kontrol("tepsi: Plaza seçimi öne getirme çağrısı yaptı (one_getir_say +%d)" % (app.one_getir_say - b0), app.one_getir_say == b0 + 1)
	app.mod_uygula("serit")
	await _bekle(1.0)
	var ws2 := DisplayServer.window_get_size()
	_kontrol("tepsi: şerit modunda ana pencere %dx%d (küçük)" % [ws2.x, ws2.y], app.mod == "serit" and ws2.x < 200)
	var b1: int = app.one_getir_say
	app._tepsi._secildi(0)
	await _bekle(0.8)
	var ws3 := DisplayServer.window_get_size()
	_kontrol("tepsi: şerit modundan Plaza -> plaza %dx%d görünür" % [ws3.x, ws3.y], app.mod == "plaza" and ws3.x >= 400 and app._plaza != null and app.one_getir_say == b1 + 1)
	# plaza zaten açıkken Plaza seçimi: görünürse öne getirir, hata yok
	var b2: int = app.one_getir_say
	app._tepsi._secildi(0)
	await _bekle(0.4)
	_kontrol("tepsi: plaza açıkken Plaza seçimi öne getirir (+1) ve plaza kalır", app.mod == "plaza" and app.one_getir_say == b2 + 1)
	# pencere gerçekten görünür değilse (1x1) aynı mod yine uygulanır
	app.mod = "plaza"
	app.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	app.get_window().content_scale_size = Vector2i.ZERO
	app._pencere_sakla()
	await _bekle(0.3)
	app._tepsi._secildi(0)
	await _bekle(0.8)
	var ws4 := DisplayServer.window_get_size()
	_kontrol("tepsi: plaza modu ama pencere 1x1 iken Plaza seçimi pencereyi geri kurar (%dx%d)" % [ws4.x, ws4.y], ws4.x >= 400)
	_kontrol("geri_yol: hap ağaca bir kare sonra eklenir (ağaçta)", gy.hap_pencere == null or gy.hap_pencere.is_inside_tree())

func _hazirla() -> void:
	app._olaylar.dogrulama_sn = 0.0
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": true, "takildi": false, "gun_sonu": true, "rekor": true}
	app.bosverilen = {}
	app.test_plaza_ekranda = true
	app._bildirim.kal_sn = 0.8
	var d0 := _veri_v8b()
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(d0)
	await _bekle(3.2)   # d0 tabana göre doğal olaylar üretir (m3 bekliyor, m1 bitti): kartları bitsin
	app._bildirim.kuyruk.clear()
	await _bekle(1.5)
	app.olay_gorsel.kayitlar.clear()
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " mod=", app.mod, " gorunum=", app.gorunum)

# ---------------------------------------------------------------- plaza
func _bolum_plaza() -> void:
	var og: OlayGorsel = app.olay_gorsel
	var pz = app._plaza
	var b0: int = app.one_getir_say
	_kontrol("plaza hazır: 3B sahne + katlar (%d)" % pz.kat_sayisi(), app.mod == "plaza" and pz.kat_sayisi() >= 2)
	var key: String = pz.kat_key_of_mid("m2")
	var key_b: String = pz.kat_key_of_mid("m1")
	_not("m2 kat anahtarı", key)
	_kontrol("plaza: m2 bir kata bağlı (Fluff Frenzy)", key != "")
	# --- bekliyor olayı: kart yok, ses var
	app.ses_acik = true   # başka bir testin ayar dosyasına bıraktığı "ses":false bu testi bozmasın
	_saat(0)
	var kart0: int = app._bildirim.kart_say
	var ses0: int = app._bildirim.ses_say
	var sess0: int = app._bildirim.sessiz_say
	var e_bek := _olay("bekliyor", "m2")
	app._olay_dagit(e_bek)
	_kontrol("plaza ekranda: köşe kartı açılmadı (kart_say %d -> %d, pencere yok, kuyruk boş)" % [kart0, app._bildirim.kart_say], app._bildirim.kart_say == kart0 and app._bildirim.pencere == null and app._bildirim.kuyruk.is_empty())
	_kontrol("plaza ekranda: ses sayacı 1 arttı (%d -> %d, son_ses=%s)" % [ses0, app._bildirim.ses_say, app._bildirim.son_ses], app._bildirim.ses_say == ses0 + 1 and app._bildirim.son_ses == "bekliyor" and app._bildirim.sessiz_say == sess0 + 1)
	_kontrol("olay kaydı OlayGorsel'de (bekliyor, mid m2)", og.kayit_of("m2").get("tur", "") == "bekliyor")
	var r: PackedVector2Array = pz.kat_on(key)
	_not("olay katı ön yüz çokgeni", r)
	# --- yanıp sönme kareleri
	var oranlar := {}
	for t in [200, 550, 900, 1250, 1600, 1950, 2500]:
		_saat(t)
		await _kare(1)
		pz._ovr.queue_redraw()
		await _kare(3)
		var img := _plaza_img()
		oranlar[t] = _oran_poli(img, r, AMBER)
		if t == 200:
			_kaydet_img(img, "plaza_flash_acik")
		if t == 550:
			_kaydet_img(img, "plaza_flash_kapali")
	_not("amber oranı t(ms)", oranlar)
	_kontrol("yanıp sönme: t=0,2 sn katta olay rengi baskın (%.2f > 0,45)" % oranlar[200], oranlar[200] > 0.45)
	_kontrol("yanıp sönme: t=0,55 sn baskın değil (%.2f < 0,15)" % oranlar[550], oranlar[550] < 0.15)
	_kontrol("yanıp sönme: t=0,9 sn yine baskın (%.2f > 0,45)" % oranlar[900], oranlar[900] > 0.45)
	_kontrol("yanıp sönme: 3 kez (0,2 / 0,9 / 1,6 açık; 0,55 / 1,25 / 1,95 kapalı)", oranlar[1600] > 0.45 and oranlar[1250] < 0.15 and oranlar[1950] < 0.15)
	_kontrol("yanıp sönme bitti: t=2,5 sn baskın değil (%.2f)" % oranlar[2500], oranlar[2500] < 0.15)
	# --- balon (t=2,5 sn: balon açık)
	var ad := String(app._mudur_bul("m2").get("ad", ""))
	var bk: Array = pz.balon_kayit
	var metin := String(bk[0]["metin"]) if bk.size() == 1 else ""
	_not("balon metni", metin)
	metin = metin.replace(" · " + Bekleme.yas_metni(Bekleme.yas_sn(app._mudur_bul("m2"))) + ":", ":")   # v10a: balon yaşı eklendi ("Seni bekliyor · 15 dk:"); eski kontrol yaşsız biçimle
	_kontrol("balon: 1 balon, metin '%s · Seni bekliyor: ...' doğru ad" % ad, bk.size() == 1 and metin.begins_with(ad + " · " + Dil.t("Seni bekliyor:") + " v76'ya geçeyim mi?"))
	_kontrol("balon: doğru kat (kat_key m2'nin katı)", bk.size() == 1 and String(bk[0]["kat_key"]) == key)
	var soru_len := metin.length() - (ad + " · " + Dil.t("Seni bekliyor:") + " ").length()
	_kontrol("balon: soru ≤ 60 harf (%d)" % soru_len, soru_len <= 60)
	if bk.size() == 1:
		var br: Rect2 = bk[0]["rect"]
		_kontrol("balon: pencere içinde, binanın dışına taşmıyor (%s)" % str(br), Rect2(0, 0, 420, 660).encloses(br))
		var kr: Rect2 = pz.kat_rect(key)
		_kontrol("balon: katın hemen yanında/altında-üstünde, katı örtmüyor (dikey boşluk %.0f px, merkez farkı %.0f px)" % [maxf(br.position.y - kr.end.y, kr.position.y - br.end.y), absf(br.get_center().y - kr.get_center().y)], (br.position.y >= kr.end.y - 1.0 or br.end.y <= kr.position.y + 1.0) and absf(br.get_center().y - kr.get_center().y) <= kr.size.y + br.size.y)
	_kaydet_img(_plaza_img(), "plaza_balon")
	await _topla("plaza balon", _plaza_cizim())
	_kontrol("balon: metin çiziliyor (yazı kaydında 'bekliyor')", _yazi_icerir(Dil.t("Seni bekliyor")))
	# --- balon kapanır, rozet kalır (t=10,5 sn)
	_saat(10500)
	await _kare(1)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("10 sn sonra balon kapandı (balon sayısı %d)" % pz.balon_kayit.size(), pz.balon_kayit.is_empty())
	_kontrol("10 sn sonra rozet görünür (m2)", pz.rozet_kayit.has("m2"))
	if pz.rozet_kayit.has("m2"):
		var rr: Rect2 = pz.rozet_kayit["m2"]
		var img2 := _plaza_img()
		var pc := img2.get_pixel(int(rr.position.x + rr.size.x - 5), int(rr.get_center().y))
		_kontrol("rozet: kehribar #F5B83D zeminli (piksel uzaklığı %.2f)" % _uzak(pc, AMBER), _uzak(pc, AMBER) < 0.12)
		_kaydet_img(img2, "plaza_rozet")
	await _topla("plaza rozet", _plaza_cizim())
	_kontrol("rozet: simge + metin 'BEKLİYOR' (renk tek başına değil)", _yazi_icerir(Dil.t("BEKLİYOR")))
	# --- bekliyor rozeti 5 dk sonra da duruyor
	_saat(300000)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("bekliyor rozeti 5 dk sonra da duruyor", pz.rozet_kayit.has("m2"))
	# --- müdür waiting'den çıkınca söner
	var d2 := _veri_v8b()
	for fl in d2["floors"]:
		for m in fl["managers"]:
			if String(m["id"]) == "m2":
				m["state"] = "working"
	_ver(d2)
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("müdür waiting'den çıkınca rozet söndü", not pz.rozet_kayit.has("m2") and og.kayit_of("m2").is_empty())
	# --- Boşver
	_ver(_veri_v8b())
	_saat(400000)
	app._olay_dagit(_olay("bekliyor", "m2"))
	pz._ovr.queue_redraw()
	await _kare(3)
	_saat(420000)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("Boşver öncesi: rozet var", pz.rozet_kayit.has("m2"))
	app.bosver("m2")
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("Boşver'e basınca rozet söndü", not pz.rozet_kayit.has("m2"))
	app.bosverilen = {}
	_ver(_veri_v8b())
	og.kayitlar.clear()
	# --- bitti olayı: balon + rozet 60 sn
	_saat(500000)
	var kart1: int = app._bildirim.kart_say
	var ses1: int = app._bildirim.ses_say
	app._olay_dagit(_olay("bitti", "m1"))
	_kontrol("bitti: plaza ekranda kart yok, ses +1 (%s)" % app._bildirim.son_ses, app._bildirim.kart_say == kart1 and app._bildirim.ses_say == ses1 + 1 and app._bildirim.son_ses == "bitti")
	var rb: PackedVector2Array = pz.kat_on(key_b)
	var ob := {}
	for t in [200, 550, 900]:
		_saat(500000 + t)
		pz._ovr.queue_redraw()
		await _kare(3)
		ob[t] = _oran_poli(_plaza_img(), rb, YESIL)
	_kontrol("bitti yanıp sönme: yeşil 0,2 sn baskın (%.2f) · 0,55 sn değil (%.2f) · 0,9 sn baskın (%.2f)" % [ob[200], ob[550], ob[900]], ob[200] > 0.45 and ob[550] < 0.15 and ob[900] > 0.45)
	_saat(502500)
	pz._ovr.queue_redraw()
	await _kare(3)
	var bm := String(pz.balon_kayit[0]["metin"]) if pz.balon_kayit.size() >= 1 else ""
	_not("bitti balon metni", bm)
	var ad1 := String(app._mudur_bul("m1").get("ad", ""))
	_kontrol("bitti balonu: '%s işi bitti: Silah sistemi tamamlandı' doğru ad + kat" % OlayGorsel.tamlama(ad1), bm.begins_with(Dil.t("%s işi bitti: %s") % [OlayGorsel.tamlama(ad1), "Silah sistemi tamamlandı"]) and String(pz.balon_kayit[0]["kat_key"]) == key_b)
	_kaydet_img(_plaza_img(), "plaza_balon_bitti")
	_saat(500000 + 59000)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("bitti rozeti 59. sn'de duruyor", pz.rozet_kayit.has("m1"))
	_kaydet_img(_plaza_img(), "plaza_rozet_bitti")
	_saat(500000 + 61000)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("bitti rozeti 61. sn'de söndü", not pz.rozet_kayit.has("m1") and og.kayit_of("m1").is_empty())
	# hover ile söner
	_saat(600000)
	app._olay_dagit(_olay("bitti", "m1"))
	_saat(600000 + 12000)
	pz._og_tik()
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("bitti rozeti 12. sn'de var", pz.rozet_kayit.has("m1"))
	pz.vurgula({"tip": "kat", "kat_key": key_b})
	await _kare(3)
	_kontrol("bitti rozeti kat üstüne gelince 'görüldü' sayılıp söndü", not pz.rozet_kayit.has("m1"))
	# --- gun_sonu / rekor: mor, balon, kart yok
	_saat(700000)
	var kart2: int = app._bildirim.kart_say
	app._olay_dagit({"tur": "gun_sonu", "metin": "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max", "zaman": 0.0, "simdi": 0.0})
	pz._ovr.queue_redraw()
	await _kare(3)
	_kontrol("gun_sonu: balon mor çerçeveli, kart yok", pz.balon_kayit.size() == 1 and String(pz.balon_kayit[0]["tur"]) == "gun_sonu" and app._bildirim.kart_say == kart2)
	var gb: Rect2 = pz.balon_kayit[0]["rect"] if pz.balon_kayit.size() == 1 else Rect2()
	if gb.size.x > 0.0:
		var gi := _plaza_img()
		var gp := gi.get_pixel(int(gb.position.x + gb.size.x * 0.5), int(gb.position.y) + 1)
		_kontrol("gun_sonu: çerçeve #A78BFA (uzaklık %.2f)" % _uzak(gp, MOR), _uzak(gp, MOR) < 0.12)
	og.kayitlar.clear()
	# --- olay / veri yenilemesi odak çalmaz
	_kontrol("odak: olaylar ve veri yenilemeleri sırasında öne getirme çağrısı yok (one_getir_say %d -> %d)" % [b0, app.one_getir_say], app.one_getir_say == b0)

func _bolum_kart_geri_donus() -> void:
	# plaza küçültülmüş / ekranda değil: kart eskisi gibi çıkar
	var kart0: int = app._bildirim.kart_say
	app.test_plaza_ekranda = false
	OlayGorsel.sahte_ms = -1
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _bekle(0.5)
	_kontrol("plaza ekranda değilken kart eskisi gibi çıkar (kart_say %d -> %d)" % [kart0, app._bildirim.kart_say], app._bildirim.kart_say == kart0 + 1)
	await _bekle(1.6)
	# işçi bitti türü (görsel olay değil) plaza ekrandayken eski kart yolunda
	app.test_plaza_ekranda = true
	var kart1: int = app._bildirim.kart_say
	var ev := {"tur": "isci_bitti", "ad": "Ada", "mudur_ad": "Geronimo", "kat": "Fluff Frenzy", "mid": "m1", "wid": "w1", "tip": "uygulayici", "sure": 120.0, "desc": "deneme", "zaman": 0.0, "simdi": 0.0}
	app._olay_dagit(ev)
	await _bekle(0.4)
	_kontrol("işçi bitti (görsel olay dışı): kart eski yolla çıkar", app._bildirim.kart_say == kart1 + 1)
	await _bekle(1.6)
	app._bildirim.kuyruk.clear()
	app.olay_gorsel.kayitlar.clear()

## v10.7: görünen kart kaybolana kadar bekle (en çok 10 sn), sırayı boşalt.
func _kart_bosalt() -> void:
	app._bildirim.kuyruk.clear()
	var n := 0
	while app._bildirim.pencere != null and n < 50:
		await _bekle(0.2)
		n += 1

# ---------------------------------------------------------------- ofis
func _bolum_ofis() -> void:
	var key: String = app._plaza.kat_key_of_mid("m2")
	_ver(_veri_v8b())
	app.kat_ac(key)
	await _bekle(1.2)
	_kontrol("ofis görünümü açık (gorunum=%s)" % app.gorunum, app.gorunum == "ofis" and app._ofis != null)
	var of = app._ofis
	var idx := -1
	for i in of._ist.size():
		if String(of._ist[i].get("mid", "")) == "m2":
			idx = i
	_kontrol("ofis: m2 müdürü kayıtlı", idx >= 0)
	if idx < 0:
		return
	var k: Node3D = of._ist[idx]["k"]
	var sh1: Node3D = (k.get_meta("p") as Dictionary)["sh"][1]
	var rest: Vector3 = sh1.rotation_degrees
	var yrest := k.position.y
	_saat(800000)
	await _kart_bosalt()
	var kof: int = app._bildirim.kart_say
	var sof: int = app._bildirim.ses_say
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _kare(2)
	_kontrol("v10.7 ofis görünümünde bekliyor köşe kartı çıkıyor (kart_say %d -> %d, pencere %s)" % [kof, app._bildirim.kart_say, str(app._bildirim.pencere != null and app._bildirim.pencere.visible)], app._bildirim.kart_say == kof + 1 and app._bildirim.pencere != null and app._bildirim.pencere.visible)
	_kontrol("v10.7 ofis görünümünde bekliyor sesi çalıyor (ses_say %d -> %d)" % [sof, app._bildirim.ses_say], app._bildirim.ses_say == sof + 1 and app._bildirim.son_ses == "bekliyor")
	_kontrol("v10.7 ofis listesinde m2 kartı yanıp sönen çerçeve için olay kaydını görüyor", of.og != null and not of.og.kayit_of("m2").is_empty() and OlayGorsel.rozet_acik(of.og.kayit_of("m2"), OlayGorsel.simdi_ms()))
	# ofis görünümünde plaza katmanı görünmez: kart eskisi gibi çıkar (kullanıcı balonu göremez)
	_kontrol("ofis görünümünde kart yerine balon denenmez (plaza_ekranda=false)", not app.plaza_ekranda())
	var farklar := 0
	var son := Vector3.ZERO
	for t in [100, 250, 400, 550]:
		_saat(800000 + t)
		of.ilerle(of._n + 1)
		if (sh1.rotation_degrees - rest).length() > 20.0 and not sh1.rotation_degrees.is_equal_approx(son):
			farklar += 1
		son = sh1.rotation_degrees
	_kontrol("ofis: bekliyor olayında müdür el sallıyor (%d farklı kol açısı, dinlenme %s -> %s)" % [farklar, str(rest), str(son)], farklar >= 3)
	await _kare(2)
	of._ovr.queue_redraw()
	await _kare(2)
	_kaydet_img(root.get_viewport().get_texture().get_image(), "ofis_el_sallama")
	_saat(800000 + 3500)
	of.ilerle(of._n + 1)
	_kontrol("ofis: 3 sn sonra kol eski konuma döndü", (sh1.rotation_degrees - rest).length() < 1.0 and not of.olay_anim_aktif("m2"))
	await _hatirlatma_bolumu()
	# bitti: zıplama
	_saat(900000)
	app._olay_dagit(_olay("bitti", "m2"))
	var ymax := yrest
	for t in [150, 300, 450]:
		_saat(900000 + t)
		of.ilerle(of._n + 1)
		ymax = maxf(ymax, k.position.y)
	_kontrol("ofis: bitti olayında müdür zıplıyor (yükseklik +%.2f)" % (ymax - yrest), ymax - yrest > 0.1)
	_saat(900000 + 1500)
	of.ilerle(of._n + 1)
	_kontrol("ofis: zıplama bitti, yükseklik eski", absf(k.position.y - yrest) < 0.001)
	app.olay_gorsel.kayitlar.clear()
	OlayGorsel.sahte_ms = -1
	app.geri()
	await _bekle(0.8)
	var n := 0
	while app.gorunum != "plaza" and n < 4:
		app.esc()
		await _bekle(0.5)
		n += 1

# ---------------------------------------------------------------- şerit
func _bolum_serit() -> void:
	app.olay_gorsel.kayitlar.clear()
	app.mod_uygula("serit")
	await _bekle(1.2)
	var s: Serit = app._serit
	_ver(_veri_v8b())
	await _bekle(0.5)
	_kontrol("şerit hazır (oturum %d, bekleyen %d)" % [s.isler.size(), s.bekleyen], s != null and s.pencere != null and s.bekleyen == 2)
	var og: OlayGorsel = app.olay_gorsel
	var g := s.genislik
	var h := s.yuk
	_saat(0)
	await _kart_bosalt()
	var ksr: int = app._bildirim.kart_say
	var ssr: int = app._bildirim.ses_say
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _kare(2)
	_kontrol("v10.7 şerit modunda bekliyor köşe kartı çıkıyor (kart_say %d -> %d, pencere %s)" % [ksr, app._bildirim.kart_say, str(app._bildirim.pencere != null and app._bildirim.pencere.visible)], app._bildirim.kart_say == ksr + 1 and app._bildirim.pencere != null and app._bildirim.pencere.visible)
	_kontrol("v10.7 şerit modunda bekliyor sesi çalıyor (ses_say %d -> %d)" % [ssr, app._bildirim.ses_say], app._bildirim.ses_say == ssr + 1 and app._bildirim.son_ses == "bekliyor")
	await _bekle(0.6)   # odak kayma animasyonu (gerçek saat) bitsin: temiz görüntü
	# --- yanıp sönme: arka plan rengi
	var px := {}
	for t in [200, 550, 900, 1250, 2500]:
		_saat(t)
		s._fl_tik()
		s._yenile()
		await _kare(4)
		var img := _serit_img()
		px[t] = img.get_pixel(g - 5, h / 2)
		if t == 200:
			_kaydet_img(img, "serit_flash_acik")
		if t == 550:
			_kaydet_img(img, "serit_flash_kapali")
	_not("şerit arka plan pikseli", px)
	_kontrol("şerit yanıp sönme: t=0,2 sn arka plan olay rengi (uzaklık %.2f)" % _uzak(px[200], AMBER), _uzak(px[200], AMBER) < 0.08)
	_kontrol("şerit yanıp sönme: t=0,55 sn normal renk (olay renginden %.2f uzak)" % _uzak(px[550], AMBER), _uzak(px[550], AMBER) > 0.3)
	_kontrol("şerit yanıp sönme: t=0,9 sn yine olay rengi (%.2f)" % _uzak(px[900], AMBER), _uzak(px[900], AMBER) < 0.08)
	_kontrol("şerit yanıp sönme: t=1,25 sn normal, 2,5 sn (bitti) normal", _uzak(px[1250], AMBER) > 0.3 and _uzak(px[2500], AMBER) > 0.3)
	await _topla("serit flash", [s, s._a_blok, s._a_s1, s._a_s2])
	# --- 10 sn sonra sol blok rozeti
	_saat(200)
	s._fl_tik()
	s._yenile()
	await _kare(3)
	await _topla("serit flash acik", [s, s._a_blok, s._a_s1, s._a_s2])
	_saat(11000)
	s._tik()
	s._yenile()
	await _kare(4)
	var img3 := _serit_img()
	var blok := img3.get_pixel(int(Serit.SOL_W) - 6, h / 2)
	_kontrol("10 sn sonra sol blok olay renginde (uzaklık %.2f)" % _uzak(blok, AMBER), _uzak(blok, AMBER) < 0.08)
	_kaydet_img(img3, "serit_rozet_bekliyor")
	await _topla("serit rozet", [s, s._a_blok, s._a_s1, s._a_s2])
	_kontrol("sol blokta '⏳ BEKLİYOR' etiketi (simge + metin)", _yazi_icerir(Dil.t("BEKLİYOR")))
	# bekliyor durum değişene kadar kalır (5 dk)
	_saat(300000)
	s._tik()
	s._yenile()
	await _kare(4)
	var blok5 := _serit_img().get_pixel(int(Serit.SOL_W) - 6, h / 2)
	_kontrol("bekliyor rozeti 5 dk sonra da duruyor (uzaklık %.2f)" % _uzak(blok5, AMBER), _uzak(blok5, AMBER) < 0.08)
	# --- bitti: 60 sn
	og.kayitlar.clear()
	_saat(1000000)
	app._olay_dagit(_olay("bitti", "m1"))
	await _bekle(0.6)
	_saat(1000000 + 11000)
	s._tik()
	s._yenile()
	await _kare(4)
	var imgb := _serit_img()
	var blokb := imgb.get_pixel(int(Serit.SOL_W) - 6, h / 2)
	_kontrol("bitti: 11 sn sonra sol blok yeşil (uzaklık %.2f), odak bitti oturumunda (%s)" % [_uzak(blokb, YESIL), s._odak_mid], _uzak(blokb, YESIL) < 0.08 and s._odak_mid == "m1")
	_kaydet_img(imgb, "serit_rozet_bitti")
	await _topla("serit bitti", [s, s._a_blok, s._a_s1, s._a_s2])
	_kontrol("sol blokta '✓ BİTTİ' etiketi", _yazi_icerir(Dil.t("BİTTİ")))
	_saat(1000000 + 59000)
	s._tik()
	_kontrol("bitti rozeti 59. sn'de duruyor", og.sayilar()["bitti"] == 1)
	_saat(1000000 + 61000)
	s._tik()
	s._yenile()
	await _kare(4)
	var blokc := _serit_img().get_pixel(int(Serit.SOL_W) - 6, h / 2)
	_kontrol("bitti 61. sn: normal şirket rengine döndü (yeşilden %.2f uzak), sayaç yok" % _uzak(blokc, YESIL), _uzak(blokc, YESIL) > 0.2 and og.sayilar()["bitti"] == 0)
	# --- sayaç "⏳2 ✓1"
	og.kayitlar.clear()
	_saat(2000000)
	app._olay_dagit(_olay("bekliyor", "m2"))
	app._olay_dagit(_olay("bekliyor", "m3"))
	app._olay_dagit(_olay("bitti", "m1"))
	await _bekle(0.6)
	_saat(2000000 + 12000)
	s._tik()
	s._yenile()
	await _kare(4)
	_kontrol("sayaç metni '%s' (2 bekliyor … ✓ 1 bitti)" % s.sayac_metni(), s.sayac_metni().find(Dil.t("%d bekliyor") % 2) >= 0 and s.sayac_metni().find("✓ " + Dil.t("%d bitti") % 1) >= 0)
	_kontrol("sayaç (OlayGorsel) '%s' = '⏳2 ✓1'" % og.sayac_metni(), og.sayac_metni() == "⏳2 ✓1")
	_kaydet_img(_serit_img(), "serit_sayac")
	await _topla("serit sayac", [s, s._a_blok, s._a_s1, s._a_s2])
	_kontrol("sayaç çiziliyor: 2 ve 1 rakamları", _yazi_icerir("2") and _yazi_icerir("1"))
	# --- bekliyor öncelikli döner
	var oturumlar := []
	for i in 8:
		s.sonraki_oturum()
		oturumlar.append(s._odak_mid)
	var bek_say := 0
	for m in oturumlar:
		if m == "m2" or m == "m3":
			bek_say += 1
	_not("döngü sırası (8 dönüş)", oturumlar)
	_kontrol("bekliyor öncelikli: 8 dönüşün %d'inde bekleyen oturum (≥ 4), her 2 dönüşte bir" % bek_say, bek_say >= 4 and oturumlar[0] in ["m2", "m3"] and oturumlar[2] in ["m2", "m3"])
	# --- bekliyor durumdan çıkınca (Boşver) şerit rozeti söner
	app.bosver("m2")
	app.bosver("m3")
	_saat(2000000 + 13000)
	s._tik()
	await _kare(2)
	_kontrol("Boşver: bekliyor sayacı sıfırlandı (%s)" % s.sayac_metni(), og.sayilar()["bekliyor"] == 0)
	app.bosverilen = {}
	_ver(_veri_v8b())
	og.kayitlar.clear()
	OlayGorsel.sahte_ms = -1
	app.mod_uygula("plaza")
	await _bekle(1.0)

# ---------------------------------------------------------------- bildirim modu: kart kenarı
func _bolum_bildirim_kart() -> void:
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	app._bildirim.kal_sn = 2.5
	app._bildirim.kuyruk.clear()
	var kart0: int = app._bildirim.kart_say
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _bekle(1.2)
	_kontrol("bildirim modu: kart çıkıyor (kart_say %d -> %d)" % [kart0, app._bildirim.kart_say], app._bildirim.kart_say == kart0 + 1 and app._bildirim.pencere != null)
	if app._bildirim.pencere != null:
		var ki: Image = app._bildirim.pencere.get_texture().get_image()
		var kp := ki.get_pixel(Kart.W / 2, 3)
		_kontrol("kart kenarı bekliyor: #F5B83D (uzaklık %.2f)" % _uzak(kp, AMBER), _uzak(kp, AMBER) < 0.1)
		_kaydet_img(ki, "kart_bekliyor")
		await _topla("kart bekliyor", [app._bildirim.kart])
	await _bekle(3.5)
	var kart1: int = app._bildirim.kart_say
	app._olay_dagit(_olay("bitti", "m1"))
	await _bekle(1.2)
	if app._bildirim.pencere != null:
		var ki2: Image = app._bildirim.pencere.get_texture().get_image()
		var kp2 := ki2.get_pixel(Kart.W / 2, 3)
		_kontrol("kart kenarı bitti: #4CC38A (uzaklık %.2f)" % _uzak(kp2, YESIL), app._bildirim.kart_say == kart1 + 1 and _uzak(kp2, YESIL) < 0.1)
		_kaydet_img(ki2, "kart_bitti")
	else:
		_kontrol("kart kenarı bitti: kart çıktı", false)
	await _bekle(3.5)
	# v10.6: arka planda iş sürerken bekliyor kartı: 3. satırda "arkada sürüyor · 20 dk" (yalnız geçen süre)
	var kart2: int = app._bildirim.kart_say
	var es := _olay("bekliyor", "m2")
	var sn := Time.get_unix_time_from_system()
	es["simdi"] = sn
	es["suruyor_ts"] = sn - 20.0 * 60.0 - 10.0
	var sur := Kart.suruyor_metni(es, sn)
	app._olay_dagit(es)
	await _bekle(1.2)
	_kontrol("sürüyor kartı çıkıyor (kart_say %d -> %d)" % [kart2, app._bildirim.kart_say], app._bildirim.kart_say == kart2 + 1 and app._bildirim.pencere != null)
	if app._bildirim.pencere != null:
		await _topla("kart suruyor", [app._bildirim.kart])
		_kontrol("sürüyor kartı: '%s' çiziliyor" % sur, _yazi_icerir(sur))
		var alt_s := String(Kart.icerik(es, sn)["alt"])
		_kontrol("sürüyor kartı: alt satır kesilmeden sığıyor ('%s')" % alt_s, _yazi_icerir(alt_s) and not alt_s.ends_with("…"))
		_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "kart_suruyor")
	await _bekle(3.5)
	app._bildirim.kuyruk.clear()
	app.olay_gorsel.kayitlar.clear()
	app.mod_uygula("plaza")
	await _bekle(1.0)

# ---------------------------------------------------------------- performans (gerçek saat)
func _bolum_performans() -> void:
	OlayGorsel.sahte_ms = -1
	app.test_plaza_ekranda = true
	app.olay_gorsel.kayitlar.clear()
	_ver(_veri_v8b())
	await _bekle(0.5)
	var pz = app._plaza
	var sayac := [0]
	var bag := func(): sayac[0] += 1
	pz._ovr.draw.connect(bag)
	await _bekle(2.0)
	var taban_fps: float = float(sayac[0]) / 2.0
	sayac[0] = 0
	var hz0: int = app._hizli_say
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _bekle(0.1)
	_kontrol("yanıp sönme sırasında hızlı mod açık (_hizli_say %d -> %d)" % [hz0, app._hizli_say], app._hizli_say == hz0 + 1)
	await _bekle(3.4)
	_kontrol("yanıp sönme bitince hızlı mod kapandı (_hizli_say %d)" % app._hizli_say, app._hizli_say == hz0)
	sayac[0] = 0
	await _bekle(2.0)
	var fps_plaza: float = float(sayac[0]) / 2.0
	_kontrol("plaza: yanıp sönme sonrası çizim %.1f/sn ≤ taban %.1f/sn + 1 (taban = olaysız v8 ölçümü; bekleyen katta ilerle() 5 fps + veri turu)" % [fps_plaza, taban_fps], fps_plaza <= taban_fps + 1.0)
	var t_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_not("ortalama süreç süresi / kare (ms)", t_ms)
	pz._ovr.draw.disconnect(bag)
	# şerit
	app.olay_gorsel.kayitlar.clear()
	app.mod_uygula("serit")
	await _bekle(1.2)
	var s: Serit = app._serit
	_ver(_veri_v8b())
	var sc := [0]
	var bag2 := func(): sc[0] += 1
	s.draw.connect(bag2)
	await _bekle(2.0)
	var taban_serit: float = float(sc[0]) / 2.0
	sc[0] = 0
	var hz1: int = app._hizli_say
	app._olay_dagit(_olay("bekliyor", "m2"))
	await _bekle(0.1)
	_kontrol("şerit yanıp sönme sırasında hızlı mod açık (%d -> %d)" % [hz1, app._hizli_say], app._hizli_say > hz1)
	await _bekle(3.4)
	_kontrol("şerit yanıp sönme bitince hızlı mod kapandı (_hizli_say %d)" % app._hizli_say, app._hizli_say == hz1)
	sc[0] = 0
	await _bekle(2.0)
	var fps_serit: float = float(sc[0]) / 2.0
	_kontrol("şerit: yanıp sönme sonrası çizim %.1f/sn ≤ 5 (taban %.1f/sn)" % [fps_serit, taban_serit], fps_serit <= 5.0)
	s.draw.disconnect(bag2)
	app.olay_gorsel.kayitlar.clear()
	app.mod_uygula("plaza")
	await _bekle(1.0)

# ---------------------------------------------------------------- gerçek veri (-Ornek 0)
func _bolum_gercek_veri() -> void:
	var okuyucu := Okuyucu.new()
	var d: Dictionary = okuyucu.tara()
	var nk: int = (d.get("floors", []) as Array).size()
	app.veri_kaynagi = func() -> Dictionary: return okuyucu.tara()
	app._tara()
	await _bekle(1.0)
	_kontrol("gerçek veri: tarama + çizim çöktürmedi (%d kat, plaza %s)" % [nk, str(app._plaza != null)], app._plaza != null)
	# gerçek katlardan ilk müdür için olay çiz
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			var mid := String(m.get("id", ""))
			app._olay_dagit(app._olaylar._bilgi("bekliyor", m, String(f.get("name", "")), mid))
			await _bekle(0.5)
			_kontrol("gerçek veri: bekliyor olayı çizildi (%s)" % String(f.get("name", "")), app.olay_gorsel.kayit_of(mid).get("tur", "") == "bekliyor")
			app.olay_gorsel.kayitlar.clear()
			return
	_kontrol("gerçek veri: kat yok (olay denenemedi, ama çökme yok)", true)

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
	_kontrol("okunurluk: %d yazı stili, en küçük %d px (≥ 11), en düşük kontrast %.2f (≥ 4,5)" % [tum.size(), min_px, min_oran], kal == 0 and tum.size() >= 8)

## v10.7: hâlâ bekleyen müdüre 2 dk ve 5 dk hatırlatma (ses + köşe kartı; ofis görünümünde), en çok 2 kez; bekleme bitince durur.
func _hatirlatma_bolumu() -> void:
	app.test_hatirlatma = true
	await _kart_bosalt()
	var h0: int = app.hatirlatma_say
	_saat(800000 + 60000)
	app._hatirlatma_kontrol()
	_kontrol("hatırlatma: 1 dk'da henüz yok (%d)" % (app.hatirlatma_say - h0), app.hatirlatma_say == h0)
	var k1: int = app._bildirim.kart_say
	var s1: int = app._bildirim.ses_say
	_saat(800000 + 121000)
	app._hatirlatma_kontrol()
	await _kare(2)
	_kontrol("hatırlatma: 2 dk'da 1. hatırlatma: ses + kart (hat %d, kart %d -> %d, ses %d -> %d)" % [app.hatirlatma_say - h0, k1, app._bildirim.kart_say, s1, app._bildirim.ses_say],
		app.hatirlatma_say == h0 + 1 and app._bildirim.kart_say == k1 + 1 and app._bildirim.ses_say == s1 + 1 and app._bildirim.son_ses == "bekliyor")
	app._hatirlatma_kontrol()
	_kontrol("hatırlatma: aynı anda tekrar yok", app.hatirlatma_say == h0 + 1)
	await _kart_bosalt()
	_saat(800000 + 301000)
	app._hatirlatma_kontrol()
	_saat(800000 + 900000)
	app._hatirlatma_kontrol()
	_kontrol("hatırlatma: 5 dk'da 2. hatırlatma, sonra bir daha yok (toplam %d)" % (app.hatirlatma_say - h0), app.hatirlatma_say == h0 + 2)
	# bekleme biterse (veri senkronu kaydı siler) hatırlatma kaydı da düşer
	app._olay_dagit(_olay("bekliyor", "m2"))
	app.olay_gorsel.kayitlar.erase("m2")
	_saat(800000 + 900000 + 200000)
	app._hatirlatma_kontrol()
	_kontrol("hatırlatma: bekleme bitince yok ve kayıt silindi", app.hatirlatma_say == h0 + 2 and not app._hatir.has("m2"))
	app.test_hatirlatma = false
	await _kart_bosalt()
	_saat(800000 + 3500)
