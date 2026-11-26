extends SceneTree
## v9.4: Claude'a cevap (detay çipleri, cevap penceresi, düğmeler). claude:// ve yapistir.exe TEST MODUNDA çağrılmaz; yalnız sayaç/son_claude_url.
## Gizli masaüstü: calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v94.gd
var app: Control
var sonuc: Array = []
var _guncel: Dictionary

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/v94_%s.png" % ad))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi_var(t: String) -> bool:
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return true
	return false

func _mudur(d: Dictionary, mid: String) -> Dictionary:
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return m
	return {}

func _hedef(tip: String, etiket := "") -> Dictionary:
	for h in app._detay._hedefler:
		if String(h.get("tip", "")) == tip and (etiket == "" or String(h.get("etiket", "")) == etiket):
			return h
	return {}

func _tikla(h: Dictionary) -> void:
	var r: Rect2 = h["r"]
	app.fare_tikla(r.position + r.size * 0.5, MOUSE_BUTTON_LEFT)

func _tus(te: TextEdit, kod: Key, ctrl: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kod
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	te.gui_input.emit(ev)

func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	var m2 := _mudur(_guncel, "m2")
	m2["local_id"] = "local_test-0000-aaaa"
	m2["son_mesaj"] = "Tüm incelemeler bitti. " + "Bu uzun bir son mesajdır ve detayda daha uzun gösterilmelidir. ".repeat(14)
	_mudur(_guncel, "m1").erase("local_id")
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.5)
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app.detay_ac("m2")
	await _bekle(1.0)
	await _kaydet("detay_cevap")
	_kontrol("test modu: kayıtlı", app.test)
	_kontrol("detay: CLAUDE'UN SON MESAJI başlığı, SON ÖZET yok", _yazi_var("CLAUDE'UN SON MESAJI") and not _yazi_var("SON ÖZET"))
	_kontrol("detay: uzun mesaj en çok 14 satır", Yazi.sar(Yazi.duz(String(app._mudur_bul("m2")["son_mesaj"])), 12, 330.0, Detay.MESAJ_SATIR).size() <= 14)
	_kontrol("detay: Claude'a cevap yaz düğmesi hedefte", not _hedef("cevap_yaz").is_empty())
	_kontrol("detay: Oturumu aç düğmesi hedefte", not _hedef("oturum_ac").is_empty())
	_kontrol("detay: pasif açıklaması yok (local_id var)", not _yazi_var("bulunamadı"))
	var chip := _hedef("cevap_chip", "Evet, v76'ya geç")
	_kontrol("detay: çip hedefi (Recommended temiz)", not chip.is_empty())
	_kontrol("detay: ikinci çip hedefi", not _hedef("cevap_chip", "Önce v75 QA").is_empty())
	# 1) çip tıklaması
	_tikla(chip)
	_kontrol("çip: claude_gonder_say 1", app.claude_gonder_say == 1)
	_kontrol("çip: URL doğru", app.son_claude_url == "claude://code/continue?session=local_test-0000-aaaa")
	_kontrol("çip: yalnız oturumu açar, metin yok", app.son_claude_metin == "")
	_kontrol("çip: ipucu kartı", app._geri_yol.ipucu_say == 1)
	_kontrol("test modu: yardımcı başlatılmadı", app.yapistir_baslat_say == 0 and app.yapistir_pid == -1)
	# 2) cevap penceresi
	_tikla(_hedef("cevap_yaz"))
	await _bekle(0.5)
	_kontrol("cevap penceresi açıldı", app._cevap_w != null and app._cevap_te != null)
	_kontrol("cevap penceresi: çok satırlı TextEdit ≥ 3 satır yüksekliği", app._cevap_te.size.y >= 3.0 * 20.0)
	app._cevap_te.text = "Merhaba\nikinci satır"
	await _bekle(0.3)
	await _kaydet("cevap_penceresi")
	app._cevap_w.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/v94_cevap_kutusu.png"))
	_tus(app._cevap_te, KEY_ENTER, false)
	_kontrol("düz Enter göndermez", app.claude_gonder_say == 1 and app._cevap_w != null)
	_tus(app._cevap_te, KEY_ENTER, true)
	_kontrol("Ctrl+Enter gönderdi", app.claude_gonder_say == 2 and app.son_claude_metin == "Merhaba\nikinci satır")
	_kontrol("Ctrl+Enter pencereyi kapattı", app._cevap_w == null)
	# 3) Esc
	app.cevap_ac("m2")
	await _bekle(0.3)
	app._cevap_te.text = "vazgeçilecek"
	_tus(app._cevap_te, KEY_ESCAPE, false)
	_kontrol("Esc pencereyi kapattı, gönderme yok", app._cevap_w == null and app.claude_gonder_say == 2)
	# 3b) boş cevap gönderilmez
	app.cevap_ac("m2")
	await _bekle(0.3)
	_tus(app._cevap_te, KEY_ENTER, true)
	_kontrol("boş cevap gönderilmez (pencere açık)", app.claude_gonder_say == 2 and app._cevap_w != null)
	app.cevap_kapat()
	# 4) oturumu aç
	_tikla(_hedef("oturum_ac"))
	_kontrol("Oturumu aç: URL, metin yok", app.claude_gonder_say == 3 and app.son_claude_metin == "" and app.son_claude_url.ends_with("local_test-0000-aaaa"))
	# 5) sağ tık menüsü
	app.menu_ac(Vector2(200, 400))
	var ey: Array = []
	for o in app._menu_ogeler:
		ey.append(String(o["eylem"]))
	_kontrol("menü: cevap + aç öğeleri", ("cevap:m2" in ey) and ("ac:m2" in ey))
	app._menu_calistir("cevap:m2")
	await _bekle(0.3)
	_kontrol("menü: cevap penceresi açar", app._cevap_w != null)
	app.cevap_kapat()
	app._menu_calistir("ac:m2")
	_kontrol("menü: oturumu aç", app.claude_gonder_say == 4)
	# 6) veri turu / olay claude_gonder'i artırmaz
	app.fare_tikla(Vector2(2, 2), MOUSE_BUTTON_LEFT)   # açık menüyü kapat
	var say: int = app.claude_gonder_say
	var g2 := _guncel.duplicate(true)
	_mudur(g2, "m2")["state"] = "idle"
	app.veri_ver(g2)
	await _bekle(0.5)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(0.5)
	_kontrol("veri turu/olay claude_gonder_say'ı artırmaz", app.claude_gonder_say == say)
	# 7) local_id yok
	Yazi.kayit.clear()
	app.detay_ac("m1")
	await _bekle(0.8)
	await _kaydet("detay_localsiz")
	_kontrol("local_id yok: düğmeler pasif (hedef yok)", _hedef("cevap_yaz").is_empty() and _hedef("oturum_ac").is_empty())
	_kontrol("local_id yok: açıklama yazısı", _yazi_var("Bu oturum Claude uygulamasında bulunamadı"))
	app.cevap_ac("m1")
	_kontrol("local_id yok: cevap penceresi açılmaz", app._cevap_w == null)
	var gs: int = app.claude_gonder_say
	app.fare_tikla(Vector2(200, 330), MOUSE_BUTTON_LEFT)
	_kontrol("local_id yok: rastgele tık göndermez", app.claude_gonder_say == gs)
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)
