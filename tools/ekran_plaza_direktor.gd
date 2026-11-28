extends SceneTree
## Overtime v10.1a: Stüdyo Direktörü (plaza ★ rozeti, köşe pencere, çatı lambası, giriş anı, şerit, bildirim kartı) + plaza hover kartı camları örtmez.
## YALNIZ gizli masaüstünde (kendi masaüstünde pencereli Godot YOK):
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_plaza_direktor.gd      (İngilizce arayüz; varsayılan)
##   $env:OFIS_DIL="tr"; powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_plaza_direktor.gd
## Veri: tests/fixtures/ornek_model_en.json (Moonlight Games: m5 Fable müdür, çalışıyor; diğer katlarda direktör yok).
## Görüntüler: shots/v101a_*.png

const T0 := 1000000
const GORUNUMLER := ["kapali", "kesit"]
const EKRAN := Rect2(0, 0, 420, 660)

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var _kayit: Array = []
var mid_dir := "m5"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/v101a_%s.png" % ad)

func _kaydet_img(img: Image, ad: String) -> void:
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _ekran(ad: String) -> void:
	await _kare(4)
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

func _yazi_biter(son: String) -> bool:
	for k in _kayit:
		if String(k["m"]).ends_with(son):
			return true
	return false

func _mudur(d: Dictionary, mid: String) -> Dictionary:
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return m
	return {}

func _kat_key_mid(mid: String) -> String:
	for f in app._veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return String(f.get("key", ""))
	return ""

func _plaza_ciz() -> void:
	app._plaza._ovr.queue_redraw()
	app._ust.queue_redraw()
	await _kare(4)

func _gorunum(v: String) -> void:
	app.plaza_gorunum_ayarla(v)
	await _gecis_bekle()
	app.fare_hareket(Vector2(-1, -1))
	await _bekle(0.6)
	await _plaza_ciz()

func _lila_say() -> int:
	var n := 0
	for k in app._plaza._katlar:
		for pd in k["pen_d"]:
			if String(pd["d"]) == "d":
				n += 1
	return n

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	if OS.get_environment("OFIS_DIL") == "":
		OS.set_environment("OFIS_DIL", "en")
	var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app._olaylar.dogrulama_sn = 0.0
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": true, "takildi": false, "gun_sonu": true, "rekor": true}
	app.bosverilen = {}
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(taban.duplicate(true))
	await _bekle(3.2)
	app._bildirim.kuyruk.clear()
	await _bekle(1.0)
	app.olay_gorsel.kayitlar.clear()
	app.yogunluk_zorla("normal", false)
	print("DIL=", "en" if Dil.en_mi() else "tr", " floors=", (app._veri.get("floors", []) as Array).size(), " gorunum=", app.gorunum)
	await _bolum_plaza()
	await _bolum_giris()
	await _bolum_hover()
	await _bolum_serit_kart()
	OlayGorsel.sahte_ms = -1
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- 1) plaza: ★ rozeti, köşe pencere, çatı lambası
func _bolum_plaza() -> void:
	print("== plaza direktör öğeleri")
	var m5: Dictionary = _mudur(app._veri, mid_dir)
	_kontrol("veri: m5 direktor=true, rol '%s'" % String(m5.get("rol", "")), bool(m5.get("direktor", false)) and String(m5.get("rol", "")) == Dil.t("Stüdyo Direktörü"))
	var kmoon := _kat_key_mid(mid_dir)
	var dir_say := 0
	for f in app._veri.get("floors", []):
		for m in f.get("managers", []):
			if bool(m.get("direktor", false)):
				dir_say += 1
	_kontrol("veride tek direktör (%d)" % dir_say, dir_say == 1)
	_not("★ rozet altın/mor kontrast (grafik nesne)", snappedf(Yazi.oran(Color("f2c14e"), Color("6b3fc4")), 0.01))
	_kontrol("★ rozeti simge kontrastı >= 3 (WCAG grafik nesne; metin yok)", Yazi.oran(Color("f2c14e"), Color("6b3fc4")) >= 3.0)
	for v in GORUNUMLER:
		await _gorunum(v)
		var pz = app._plaza
		var keys: Array = pz.dir_rozet_kayit.keys()
		_kontrol("[%s] ★ rozeti yalnız Moonlight katında (%s)" % [v, str(keys)], keys.size() == 1 and String(keys[0]) == kmoon)
		var rr: Rect2 = pz.dir_rozet_kayit.get(kmoon, Rect2())
		var pr: Rect2 = pz.plaka_rect(kmoon)
		_kontrol("[%s] rozet plakanın SOLUNDA ve kesişmiyor (rozet %s plaka %s)" % [v, str(rr), str(pr)], rr.size.x > 0.0 and rr.end.x <= pr.position.x + 0.5 and not rr.intersects(pr))
		var cakisma := ""
		for e in pz.plaka_kayit:
			if String(e["key"]) != kmoon:
				continue
			for r in e["rects"]:
				if r != rr and (r as Rect2).size.x > 0.0 and rr.intersects(r):
					cakisma += str(r) + " "
		_kontrol("[%s] ★ rozeti diğer plaka/rozetlerle çakışmıyor ('%s')" % [v, cakisma.strip_edges()], cakisma == "")
		_kontrol("[%s] rozet bina içinde" % v, rr.position.x >= 2.0 and rr.position.y >= 0.0 and rr.end.x <= 420.0)
		var ad_kesik := false
		for e in pz.plaka_kayit:
			if String(e["key"]) == kmoon:
				ad_kesik = bool(e["ad_kesik"])
				_not("[%s] moonlight plaka kaydı" % v, [e["plaka"], e["rects"], e["ad_sigar"], e["disarda"]])
		_kontrol("[%s] Moonlight plaka adı kesilmedi (öncelik kuralı)" % v, not ad_kesik)
		if v == "kapali":
			for k in pz._katlar:
				var kd_say := 0
				for pd in k["pen_d"]:
					if String(pd["d"]) == "d":
						kd_say += 1
				var pdl: Array = k["pen_d"]
				var son_d := String(pdl[PlazaP.PEN_N - 1]["d"]) if pdl.size() == PlazaP.PEN_N else ""
				if String(k["key"]) == kmoon:
					_kontrol("[kapali] Moonlight en sağ pencere lila köşe ofis ('d'), tek pencere", son_d == "d" and kd_say == 1)
				else:
					_kontrol("[kapali] '%s' katında lila pencere yok" % String(k["ad"]), kd_say == 0)
			_kontrol("PlazaP.pen_renk('d') = #B48CFF", PlazaP.pen_renk("d", 0.0, 5).to_html(false) == "b48cff")
		_kontrol("[%s] çatı lambası yanık (direktör çalışıyor)" % v, pz._dir_lamba != null and pz._dir_lamba.visible)
		await _ekran("plaza_" + v)
	# direktör çalışmıyorsa: lila pencere yok, lamba söner, ★ rozeti kalır (rütbe)
	var d := taban.duplicate(true)
	_mudur(d, mid_dir)["state"] = "idle"
	_ver(d)
	await _gorunum("kapali")
	var pz2 = app._plaza
	var lila := _lila_say()
	_kontrol("direktör idle: lila pencere yok (%d), lamba sönük, ★ rozeti duruyor" % lila, lila == 0 and not pz2._dir_lamba.visible and pz2.dir_rozet_kayit.size() == 1)
	# Fable müdür yoksa hiçbir direktör öğesi yok
	var d2 := taban.duplicate(true)
	_mudur(d2, mid_dir)["model"] = "opus"
	_ver(d2)
	await _gorunum("kapali")
	var pz3 = app._plaza
	lila = _lila_say()
	_kontrol("Fable müdür yok: ★ rozeti 0, lila pencere 0, lamba sönük", pz3.dir_rozet_kayit.is_empty() and lila == 0 and not pz3._dir_lamba.visible)
	_ver(taban.duplicate(true))
	await _gorunum("kapali")

# ---------------------------------------------------------------- 2) giriş anı
func _bolum_giris() -> void:
	print("== direktör giriş anı")
	await _gorunum("kapali")
	var pz = app._plaza
	var kmoon := _kat_key_mid(mid_dir)
	var ses0: int = app._bildirim.ses_say
	var kart0: int = app._bildirim.kart_say
	var sessiz0: int = app._bildirim.sessiz_say
	var one0: int = app.one_getir_say
	var say0: int = app.direktor_giris_say
	var ust0: bool = app.hep_ustte
	OlayGorsel.sahte_ms = T0
	app.direktor_giris_zorla(mid_dir)
	await _kare(3)
	OlayGorsel.sahte_ms = T0 + 200
	await _plaza_ciz()
	_kontrol("kanca: direktor_giris_say +1", app.direktor_giris_say == say0 + 1)
	var bk: Array = pz.balon_kayit
	var metin_bek := "★ The Director is in" if Dil.en_mi() else Dil.t("★ Direktör geldi")
	_kontrol("balon var ve metni '%s' (balon sayısı %d)" % [metin_bek, bk.size()], bk.size() == 1 and String(bk[0]["metin"]) == metin_bek and bool(bk[0]["direktor"]))
	_kontrol("balon doğru katta", bk.size() == 1 and String(bk[0]["kat_key"]) == kmoon)
	_kontrol("rozet parlıyor (t=0,2 sn, açık)", pz.dir_rozet_parla.has(kmoon))
	await _ekran("giris_balonu")
	OlayGorsel.sahte_ms = T0 + 500
	await _plaza_ciz()
	_kontrol("rozet söndü (t=0,5 sn, kapalı fazı) ama balon duruyor", not pz.dir_rozet_parla.has(kmoon) and pz.balon_kayit.size() == 1)
	OlayGorsel.sahte_ms = T0 + 900
	await _plaza_ciz()
	_kontrol("rozet tekrar parlıyor (t=0,9 sn, 3. yanıp sönme)", pz.dir_rozet_parla.has(kmoon))
	OlayGorsel.sahte_ms = T0 + 1200
	await _plaza_ciz()
	_kontrol("yanıp sönme bitti (t=1,2 sn): rozet normal, balon duruyor", not pz.dir_rozet_parla.has(kmoon) and pz.balon_kayit.size() == 1)
	OlayGorsel.sahte_ms = T0 + 9000
	await _plaza_ciz()
	_kontrol("9 sn: balon hâlâ var", pz.balon_kayit.size() == 1)
	OlayGorsel.sahte_ms = T0 + 10500
	await _bekle(0.6)
	await _plaza_ciz()
	_kontrol("10,5 sn: balon yok, kayıt silindi", pz.balon_kayit.is_empty() and pz._dir_giris.is_empty())
	_kontrol("ses sayacı artmadı", app._bildirim.ses_say == ses0)
	_kontrol("bildirim kartı çıkmadı (kart_say, sessiz_say, pencere)", app._bildirim.kart_say == kart0 and app._bildirim.sessiz_say == sessiz0 and app._bildirim.pencere == null)
	_kontrol("one_getir_say artmadı", app.one_getir_say == one0)
	_kontrol("hep üstte bayrağı değişmedi", app.hep_ustte == ust0)
	_kontrol("★ rozeti normale döndü ve duruyor", pz.dir_rozet_kayit.has(kmoon) and not pz.dir_rozet_parla.has(kmoon))
	OlayGorsel.sahte_ms = -1
	# --- otomatik tetik: ilk taramada YOK; idle -> working'te VAR; 30 dk'da bir
	var yeni_say: int = app.direktor_giris_say
	app._dir_baz = false
	app._dir_durum = {}
	app._dir_son_ms.clear()
	app._direktor_izle(_isl())
	_kontrol("açılıştaki ilk veri: giriş anı YOK", app.direktor_giris_say == yeni_say and app._dir_baz)
	var d_idle := _isl()
	_mudur(d_idle, mid_dir)["state"] = "idle"
	app._direktor_izle(d_idle)
	_kontrol("working -> idle: giriş anı yok", app.direktor_giris_say == yeni_say)
	app._direktor_izle(_isl())
	_kontrol("idle -> working: giriş anı VAR (+1)", app.direktor_giris_say == yeni_say + 1)
	app._direktor_izle(d_idle)
	app._direktor_izle(_isl())
	_kontrol("30 dk içinde ikinci idle -> working: giriş anı YOK", app.direktor_giris_say == yeni_say + 1)
	app._dir_son_ms.clear()
	var d_away := _isl()
	_mudur(d_away, mid_dir)["state"] = "away"
	app._direktor_izle(d_away)
	app._direktor_izle(_isl())
	_kontrol("away -> working (30 dk sınırı yok): giriş anı VAR (+2)", app.direktor_giris_say == yeni_say + 2)
	app._dir_durum = {}
	app._dir_son_ms.clear()
	app._direktor_izle(_isl())
	_kontrol("veride ilk kez görününce (taban kurulduktan sonra): giriş anı VAR (+3)", app.direktor_giris_say == yeni_say + 3)
	_kontrol("otomatik tetiklerde de ses/kart/öne getirme yok", app._bildirim.ses_say == ses0 and app._bildirim.kart_say == kart0 and app.one_getir_say == one0)
	pz._dir_giris.clear()
	await _bekle(0.4)

# ---------------------------------------------------------------- 3) plaza hover kartı
## Katın içinde "kat" hedefi veren noktalar (kişi dikdörtgenleri dışı), üst-orta noktaya yakından uzağa. Kat açıkken çağrılmalı.
func _kat_noktalari(k: Dictionary) -> Array:
	var pz = app._plaza
	var key := String(k["key"])
	var tam: Rect2 = pz.kat_rect_tam(key)
	var fp: PackedVector2Array = k["front"]
	var ust := fp[3].lerp(fp[2], 0.5) + Vector2(0, 6)
	var out: Array = []
	var y := tam.position.y
	while y < tam.end.y:
		var x := tam.position.x
		while x < tam.end.x:
			var c := Vector2(x, y)
			var h: Dictionary = pz.hedef_at(c)
			if String(h.get("tip", "")) == "kat" and String(h.get("kat_key", "")) == key:
				out.append(c)
			x += 6.0
		y += 6.0
	out.sort_custom(func(a, b): return a.distance_to(ust) < b.distance_to(ust))
	return out

func _hover_kat(k: Dictionary, v: String, sira: int, kontrol_et := true) -> void:
	var pz = app._plaza
	var key := String(k["key"])
	app.fare_hareket(Vector2(-1, -1))
	await _kare(2)
	var fp: PackedVector2Array = k["front"]
	var p: Vector2 = fp[3].lerp(fp[2], 0.5) + Vector2(0, 6)
	app.fare_hareket(p)
	await _kare(3)
	var gec_ok: bool = app.son_hover_kart_r.size.x == 0.0
	if sira == 0:
		_kontrol("[%s] hover gecikmesi: 3 kare sonra (<0,3 sn) kart henüz yok" % v, gec_ok)
	await _bekle(0.6)
	await _kare(3)
	# kapalıda kat hover'la açıldı: kişi dikdörtgenleri artık hedef olabilir; kat hedefi veren noktayı yeniden bul
	var ad := _kat_noktalari(k)
	var h0: Dictionary = pz.hedef_at(p)
	if not (String(h0.get("tip", "")) == "kat" and String(h0.get("kat_key", "")) == key) and not ad.is_empty():
		p = ad[0]
		app.fare_hareket(p)
		await _bekle(0.6)
		await _kare(3)
	if sira == 99:
		return
	if not kontrol_et:   # K2 kesimi: aynı katın yinelenen hover kontrolleri (4 geometri kontrolü) atlanır
		return
	var tip := String(app._hedef.get("tip", ""))
	var kr: Rect2 = app.son_hover_kart_r
	var katr: Rect2 = app.son_hover_kat_r
	_kontrol("[%s] kat '%s': hedef kat (%s) ve kart çıktı (%s)" % [v, String(k["ad"]), tip, str(kr)], tip == "kat" and kr.size.x > 0.0)
	var tam: Rect2 = pz.kat_rect_tam(key)
	_kontrol("[%s] kat '%s': kart ∩ kat = ∅ (kart %s, kat %s)" % [v, String(k["ad"]), str(kr), str(tam)], kr.size.x > 0.0 and not kr.intersects(tam) and katr == tam)
	_kontrol("[%s] kat '%s': kart ekran içinde ve ≤ 240 px" % [v, String(k["ad"])], EKRAN.encloses(kr) and kr.size.x <= 240.0 + 0.01)
	var ust_mu := kr.end.y <= tam.position.y
	_not("[%s] '%s' kart yönü" % [v, String(k["ad"])], ("üstte (boşluk %.1f)" % (tam.position.y - kr.end.y)) if ust_mu else ("altta (boşluk %.1f)" % (kr.position.y - tam.end.y)))
	# imleç takip etmez: aynı katta başka bir kat-hedefi noktasına git, kart yerinde
	var p2 := p
	for c in ad:
		if c.distance_to(p) > 30.0:
			p2 = c
			break
	app.fare_hareket(p2)
	await _kare(3)
	_kontrol("[%s] kat '%s': imleç kat içinde gezince kart kıpırdamıyor (%.0f px kaydı)" % [v, String(k["ad"]), p.distance_to(p2)], p2 != p and app.son_hover_kart_r == kr)
	app.fare_hareket(p)
	await _kare(2)

func _bolum_hover() -> void:
	print("== plaza hover kartı")
	app.hover_gecikme_sn = 0.3
	for v in GORUNUMLER:
		await _gorunum(v)
		var pz = app._plaza
		var n: int = pz._katlar.size()
		_kontrol("[%s] 4 kat görünür" % v, n == 4)
		for i in n:
			var k: Dictionary = pz._katlar[i]
			await _hover_kat(k, v, i)
			await _topla([app._ust])
			var ok_c := _yazi_biter(" ›") and not _yazi_icerir(Dil.t("Tıkla: ofisi aç"))
			_kontrol("[%s] kat '%s': kompakt satır ('N … ›'), 'Tıkla: ofisi aç' yok" % [v, String(k["ad"])], ok_c)
			if v == "kapali" and i == 0:
				await _ekran("hover_kapali_moonlight")
			if v == "kapali" and i == 2:
				await _ekran("hover_kapali_orta")
		for k in pz._katlar:
			if String(k["ad"]) == "Space Cat":
				await _hover_kat(k, v, 1, false)
				await _topla([app._ust])
				_kontrol("[%s] Space Cat: bekleyen satırı var ('%s')" % [v, Dil.t("%d oturum seni bekliyor") % 1], _yazi_icerir(Dil.t("%d oturum seni bekliyor") % 1))
		app.fare_hareket(Vector2(-1, -1))
		await _kare(3)
		_kontrol("[%s] imleç binadan çıkınca kart gider" % v, app.son_hover_kart_r.size.x == 0.0)
		# kişi hover: katı aç (kapalıda hover'la), kişinin üstüne gel
		for i in n:
			var k2: Dictionary = pz._katlar[i]
			await _hover_kat(k2, v, 99)
			await _bekle(0.5)
			var ornek_kisi := {}
			for e in k2["kisiler"]:
				if e["node"] != null and (e["rect"] as Rect2).size.x > 0.0:
					ornek_kisi = e
					break
			if ornek_kisi.is_empty():
				continue
			var rc: Rect2 = ornek_kisi["rect"]
			app.fare_hareket(rc.get_center())
			await _kare(3)
			await _bekle(0.6)
			await _kare(3)
			var tip := String(app._hedef.get("tip", ""))
			var kr: Rect2 = app.son_hover_kart_r
			var tam: Rect2 = pz.kat_rect_tam(String(k2["key"]))
			_kontrol("[%s] kişi hover '%s' (%s): kart ∩ kat = ∅, ekran içinde, ≤240" % [v, String(k2["ad"]), tip], tip == "kisi" and kr.size.x > 0.0 and not kr.intersects(tam) and EKRAN.encloses(kr) and kr.size.x <= 240.01)
			var hiza := absf(kr.get_center().x - rc.get_center().x)
			_kontrol("[%s] kişi kartı x kişi hizasında (fark %.1f; sınıra yaslanmadıysa <= 1)" % [v, hiza], hiza <= 1.0 or kr.position.x <= 4.01 or kr.end.x >= 420.0 - 4.01)
			if String(ornek_kisi["kd"]["mid"]) == mid_dir and String(ornek_kisi["kd"]["wid"]) == "":
				await _topla([app._ust])
				_kontrol("[%s] direktör kartı: başlık '%s' (mantıksal)" % [v, app.son_hover_baslik], app.son_hover_baslik.begins_with("★ ") and app.son_hover_baslik.find(Dil.t("Stüdyo Direktörü")) >= 0)
				_kontrol("[%s] direktör kartı: 'Fable' rozeti çiziliyor" % v, _yazi_icerir("Fable"))
			app.fare_hareket(Vector2(-1, -1))
			await _kare(2)

# ---------------------------------------------------------------- 4) şerit ★ + bildirim kartı ★
func _ek(e: Dictionary, dir: bool) -> Dictionary:
	var c := e.duplicate(true)
	c["direktor"] = dir
	return c

func _bolum_serit_kart() -> void:
	print("== şerit + bildirim kartı")
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	if s == null:
		_kontrol("şerit kuruldu", false)
		return
	s.fare_ustunde(true)
	_ver(taban.duplicate(true))
	await _bekle(0.8)
	if s.olay_aktif():
		s._olay["bitis"] = Time.get_ticks_msec()
		await _bekle(0.6)
	var i5 := s._idx_of(mid_dir)
	var i1 := s._idx_of("m1")
	_kontrol("şeritte m5 ve m1 oturumları var (%d, %d)" % [i5, i1], i5 >= 0 and i1 >= 0)
	s._odak_ata(s.isler[i5])
	s._sat2 = 0
	await _bekle(0.7)
	var m5_ad := String(_mudur(app._veri, mid_dir).get("ad", ""))
	_kontrol("direktör oturumu: 1. satır '★ ' önekli ('%s')" % s.satir1_metni(), s.satir1_metni().begins_with("★ ") and bool(s.isler[i5]["direktor"]))
	await _kare(3)
	if s.pencere != null:
		_kaydet_img(s.pencere.get_texture().get_image(), "serit_direktor")
	s._odak_ata(s.isler[i1])
	await _bekle(0.7)
	_kontrol("başka oturum: 1. satırda ★ yok ('%s')" % s.satir1_metni(), not s.satir1_metni().begins_with("★ ") or s.satir1_metni().begins_with("★ → "))   # v10.2b: rütbeli şeritte yol "★ → A …" ile başlar
	if s.pencere != null:
		_kaydet_img(s.pencere.get_texture().get_image(), "serit_normal")
	app.mod_uygula("plaza")
	await _bekle(1.4)
	await _gorunum("kapali")
	# bildirim kartı: direktör müdür olayında başlıkta ★, kenar rengi değişmez
	var m5: Dictionary = _mudur(app._veri, mid_dir)
	var e: Dictionary = app._olaylar._bilgi("bekliyor", m5, app._kat_adi_of(mid_dir), mid_dir)
	var c_d: Dictionary = Kart.icerik(_ek(e, true))
	var c_n: Dictionary = Kart.icerik(_ek(e, false))
	_kontrol("Kart.icerik direktör: yildiz=true, başlık adla başlıyor ('%s')" % String(c_d["ust"]), bool(c_d.get("yildiz", false)) and String(c_d["ust"]).begins_with(m5_ad))
	_kontrol("Kart.icerik normal: yildiz yok", not bool(c_n.get("yildiz", false)))
	_kontrol("kart durum/olay rengi direktörde değişmiyor", String(c_d["durum"]) == String(c_n["durum"]) and OlayGorsel.renk("bekliyor") == OlayGorsel.RENK_BEKLIYOR)
	var kart0: int = app._bildirim.kart_say
	var e2: Dictionary = e.duplicate(true)
	e2.erase("direktor")
	app._bildirim.olay(e2)
	await _bekle(0.8)
	_kontrol("Bildirim.olay direktör müdürü işaretledi (direktor=true) ve kart çıktı", bool(e2.get("direktor", false)) and app._bildirim.kart_say == kart0 + 1)
	if app._bildirim.pencere != null and app._bildirim.kart != null:
		await _kare(4)
		_kaydet_img(app._bildirim.pencere.get_texture().get_image(), "bildirim_direktor")
	var m1: Dictionary = _mudur(app._veri, "m1")
	var e3: Dictionary = app._olaylar._bilgi("bekliyor", m1, app._kat_adi_of("m1"), "m1")
	app._bildirim.olay(e3)
	_kontrol("normal müdür olayında direktor=false", not bool(e3.get("direktor", false)))
	app._bildirim.kuyruk.clear()
	await _bekle(0.3)

## İşlenmiş veri (Isimler.isle: direktor/rol alanları var); ham fikstür değil.
func _isl() -> Dictionary:
	return app._veri.duplicate(true)
