extends SceneTree
## v9.6.2: bildirim kartına tıklayınca Claude oturumu açılır. claude:// TEST MODUNDA çağrılmaz; yalnız oturum_ac_say / son_claude_url.
## Gizli masaüstü: kilitli_calistir.ps1 -Ornek 1|0 -Betik res://tools/ekran_bildirim_tikla.gd
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var mid_a := ""   ## local_id'li müdür
var mid_b := ""   ## local_id'siz müdür

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet_pencere(w: Window, ad: String) -> void:
	for i in 4:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	w.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/v962_%s.png" % ad))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi_var(t: String) -> bool:
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return true
	return false

func _olay(tur: String, mid: String, ekstra := {}) -> Dictionary:
	var e := {"tur": tur, "ad": "Test", "kat": "Test Kat", "mid": mid, "soru": "Devam edeyim mi?", "secenekler": [], "recap": "", "zaman": Time.get_unix_time_from_system() - 120.0,
		"metin": "Seni bekliyor: Devam edeyim mi?", "guncel_is": "", "baslik": ""}
	e.merge(ekstra, true)
	return e

func _kart_bekle_kapat() -> void:
	var n := 0
	while app._bildirim.pencere != null and n < 100:
		await _bekle(0.1)
		n += 1

func _initialize() -> void:
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.8)
	_guncel = app._veri.duplicate(true)
	var idler: Array = []
	for f in _guncel.get("floors", []):
		for m in f.get("managers", []):
			idler.append(String(m.get("id", "")))
	_kontrol("veri: en az 2 müdür", idler.size() >= 2)
	mid_a = idler[0]
	mid_b = idler[1]
	for f in _guncel.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid_a:
				m["local_id"] = "local_test-0000-aaaa"
			elif String(m.get("id", "")) == mid_b:
				m.erase("local_id")
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(0.5)
	# test ayar dosyasına sızmasın (v8b ses sayacı): başta sakla, sonda geri yaz
	var _eski := {"bildir": app.bildir.duplicate(), "ses": app.ses_acik, "kart": app.kart_konum, "mod": app.mod}
	app.bildir = {"bekliyor": true, "bitti": true, "isci_bitti": true, "takildi": true, "gun_sonu": true, "rekor": true}
	app.ses_acik = false
	app.kart_konum = "sag_ust"
	app.mod_uygula("bildirim")
	await _bekle(1.0)
	_kontrol("test modu + bildirim modu", app.test and app.mod == "bildirim")
	app._bildirim.temizle()
	app._bildirim.kal_sn = 4.0
	await _bekle(0.5)
	await _kart_bekle_kapat()
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	var b = app._bildirim

	# 1) local_id'li müdür: tıklanabilir kart
	b.olay(_olay("bekliyor", mid_a))
	await _bekle(0.8)
	_kontrol("A: kart göründü", b.pencere != null and b.kart != null)
	_kontrol("A: kart tıklanabilir", b.kart.tiklanabilir and b.pencere.mouse_passthrough == false)
	_kontrol("A: pencere unfocusable (NOACTIVATE)", b.pencere.unfocusable)
	_kontrol("A: hep üstte bayrağı değişmedi (test modunda kapalı)", b.pencere.always_on_top == (not app.test))
	_kontrol("A: pencere yüksekliği = kart + ipucu", b.pencere.size.y == Kart.H + Kart.IPUCU_H)
	_kontrol("A: ipucu yazısı çizildi", _yazi_var(Kart.ipucu_metni()))
	var px := 0
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(Kart.ipucu_metni()) >= 0:
			px = int(k.get("px", 0))
	_kontrol("A: ipucu ≥11 px", px >= 11)
	_kontrol("A: ⌂ düğmesi yerinde", b.dugme_pencere != null and b.dugme_pencere.visible and not b.dugme_pencere.mouse_passthrough)
	# ipucu satırı ⌂ düğmesi ile çakışmıyor (düğme y 5..27, ipucu y ≥ H-4)
	var dr := Rect2(Vector2(b.dugme_pencere.position - b.pencere.position), Vector2(b.dugme_pencere.size))
	var ir := Rect2(70, Kart.H - 4, 110, 16)
	_kontrol("A: ipucu ile ⌂ çakışmaz", not dr.intersects(ir))
	await _kaydet_pencere(b.pencere, "kart_tiklanabilir")
	# hover: kart solmaz / kapanmaz
	b.kart._giris()
	await _bekle(0.4)
	_kontrol("A: hover'da kart durur", b.pencere != null and b.kart.hover)
	await _kaydet_pencere(b.pencere, "kart_tiklanabilir_hover")
	b.kart._cikis()
	# gerçek girdi yolu: pencereye sol tık
	var gs: int = app.claude_gonder_say
	var os0: int = app.oturum_ac_say
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(150, 40)
	ev.global_position = ev.position
	b.pencere.push_input(ev, true)
	await _bekle(0.3)
	_kontrol("A tık: oturum_ac_say +1", app.oturum_ac_say == os0 + 1 and b.tikla_say == 1)
	_kontrol("A tık: claude_gonder_say +1", app.claude_gonder_say == gs + 1)
	_kontrol("A tık: URL doğru local_id", app.son_claude_url == "claude://code/continue?session=local_test-0000-aaaa")
	_kontrol("A tık: pano metni yok", app.son_claude_metin == "")
	_kontrol("A tık: yapıştırma yardımcısı yok", app.yapistir_baslat_say == 0 and app.yapistir_pid == -1)
	await _bekle(0.5)
	_kontrol("A tık: kart kapandı", b.pencere == null and b.kart == null and b.dugme_pencere == null)

	# 2) local_id'siz müdür: eski davranış
	var os1: int = app.oturum_ac_say
	Yazi.kayit.clear()
	b.olay(_olay("bekliyor", mid_b))
	await _bekle(0.8)
	_kontrol("B: kart göründü", b.pencere != null)
	_kontrol("B: tıklama geçirir, ipucu yok", b.pencere.mouse_passthrough and not b.kart.tiklanabilir and b.pencere.size.y == Kart.H and not _yazi_var(Kart.ipucu_metni()))
	_kontrol("B: unfocusable", b.pencere.unfocusable)
	await _kaydet_pencere(b.pencere, "kart_localsiz")
	b.kart.tikla()
	_kontrol("B: tikla() hiçbir şey yapmaz", app.oturum_ac_say == os1 and b.pencere != null)
	await _kart_bekle_kapat()
	_kontrol("B: süre dolunca kapandı", b.pencere == null)

	# 3) gun_sonu / rekor: değişmemiş
	Yazi.kayit.clear()
	b.olay({"tur": "gun_sonu", "tarih": "2026-11-26", "metin": "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max", "mid": mid_a})
	await _bekle(0.8)
	_kontrol("gun_sonu: kart var, tıklama geçirir, ipucu yok", b.pencere != null and b.pencere.mouse_passthrough and not b.kart.tiklanabilir and b.pencere.size.y == Kart.H and not _yazi_var(Kart.ipucu_metni()))
	await _kaydet_pencere(b.pencere, "kart_gun_sonu")
	await _kart_bekle_kapat()
	b.olay({"tur": "rekor", "metin": "Yeni rekor!", "mid": mid_a})
	await _bekle(0.8)
	_kontrol("rekor: tıklama geçirir", b.pencere != null and b.pencere.mouse_passthrough and not b.kart.tiklanabilir)
	await _kart_bekle_kapat()

	# 4) işçi olayı (müdürün local_id'si var): açılabilir
	b.olay(_olay("isci_bitti", mid_a, {"desc": "Test görevi", "sure": 600.0, "tip": "general-purpose"}))
	await _bekle(0.8)
	_kontrol("isci_bitti: müdürün local_id'si varsa tıklanabilir", b.pencere != null and b.kart.tiklanabilir and not b.pencere.mouse_passthrough)
	await _kaydet_pencere(b.pencere, "kart_isci")
	await _kart_bekle_kapat()
	b.olay(_olay("isci_bitti", mid_b, {"desc": "Test görevi", "sure": 600.0, "tip": "general-purpose"}))
	await _bekle(0.8)
	_kontrol("isci_bitti: local_id yoksa tıklama geçirir", b.pencere != null and b.pencere.mouse_passthrough)
	await _kart_bekle_kapat()

	# 5) veri turu / olay tıklama saymaz
	var os2: int = app.oturum_ac_say
	var g2 := _guncel.duplicate(true)
	for f in g2.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid_a:
				m["state"] = "idle"
	app.veri_ver(g2)
	await _bekle(0.5)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(0.5)
	_kontrol("veri turu / olay oturum_ac_say'ı artırmaz", app.oturum_ac_say == os2)
	await _kart_bekle_kapat()
	app._bildirim.temizle()

	# 6) v10.7 uzun soru: 2 satır, kelime sınırı, 2. satır "…", kart yüksekliği büyür; kısa soruda eski yükseklik
	var uzun := "Bu degisikligi once kucuk bir dalda deneyip testleri calistirdiktan sonra ana dala birlestirmemi ister misin yoksa dogrudan ana dala mi yazayim ve sonra butun surum notlarini ayri bir dosyada mi toplayayim bunu da onaylar misin lutfen cevap ver"
	var kisa_e := _olay("bekliyor", mid_a)
	var uzun_e := _olay("bekliyor", mid_a, {"soru": uzun, "metin": "Seni bekliyor: " + uzun})
	var h_kisa := Kart.yukseklik(true, kisa_e)
	var h_uzun := Kart.yukseklik(true, uzun_e)
	var sat: Array = Kart.orta_satirlar(Kart.icerik(uzun_e), uzun_e)
	_kontrol("v10.7 uzun soru: kısa kart yüksekliği eski değer (%d)" % h_kisa, h_kisa == Kart.H + Kart.IPUCU_H and Kart.orta_satirlar(Kart.icerik(kisa_e), kisa_e).size() == 1)
	_kontrol("v10.7 uzun soru: kart yüksekliği büyük (%d > %d)" % [h_uzun, h_kisa], h_uzun > h_kisa)
	_kontrol("v10.7 uzun soru: 2 satır, ikinci '…' ile biter ya da tamamı sığar", sat.size() == 2 and String(sat[1]).ends_with("…"))
	_kontrol("v10.7 uzun soru: iki satır da genişliğe sığar", Yazi.olc(String(sat[0]), Kart.ORTA_PX) <= Kart.ORTA_W and Yazi.olc(String(sat[1]), Kart.ORTA_PX) <= Kart.ORTA_W)
	_kontrol("v10.7 uzun soru: ilk satır kelime sınırında (cümle ortasında harf kesilmemiş)", String(sat[0]) == "" or uzun_e["metin"].begins_with(String(sat[0])) and (uzun_e["metin"] as String).substr(String(sat[0]).length(), 1) == " ")
	Yazi.kayit.clear()
	b.olay(uzun_e)
	await _bekle(0.8)
	_kontrol("v10.7 uzun soru: pencere yüksekliği = kart", b.pencere != null and b.pencere.size.y == h_uzun)
	_kontrol("v10.7 uzun soru: 2 satır da çizildi", _yazi_var(String(sat[0])) and _yazi_var(String(sat[1])))
	await _kaydet_pencere(b.pencere, "kart_uzun_soru")
	await _kart_bekle_kapat()
	Yazi.kayit.clear()
	b.olay(kisa_e)
	await _bekle(0.8)
	_kontrol("v10.7 kısa soru: pencere yüksekliği eski (%d)" % (Kart.H + Kart.IPUCU_H), b.pencere != null and b.pencere.size.y == Kart.H + Kart.IPUCU_H)
	await _kaydet_pencere(b.pencere, "kart_kisa_soru")
	await _kart_bekle_kapat()

	app.bildir = _eski["bildir"]
	app.ses_acik = _eski["ses"]
	app.kart_konum = _eski["kart"]
	app.mod_uygula(String(_eski["mod"]))
	app._ayar_kaydet()
	Yazi.kayit_acik = false
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)
