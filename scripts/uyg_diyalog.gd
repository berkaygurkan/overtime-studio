extends "res://scripts/uyg_gezinme.gd"
## Uygulama katmanı 4/6: Claude'a cevap, ad/rol değiştirme, genel metin penceresi, hook köprüsü diyaloğu.

# ---------------------------------------------------------------- v11: oturum aç / cevap (pano + hedef açma; ENTER ASLA GÖNDERİLMEZ)
## YALNIZ kullanıcı tıklamasıyla çağrılır (detay düğmeleri/çipler, sağ tık menüsü, cevap penceresi). Olay ya da veri turu asla çağırmaz.
## Test modunda (OFIS_TEST=1) pano, shell_open ve yardımcı ÇAĞRILMAZ; yalnız sayaç/son_claude_url/son_claude_metin kaydedilir.
var claude_gonder_say := 0
var son_claude_url := ""
var son_claude_metin := ""
var son_oturum_komut := ""
var yapistir_pid := -1
var yapistir_baslat_say := 0
var _cevap_te: TextEdit = null
var _cevap_mid := ""

static func claude_url_of(local_id: String) -> String:
	var rx := RegEx.new()
	rx.compile("^local_[A-Za-z0-9_-]+$")
	if rx.search(local_id) == null:
		return ""
	return "claude://code/continue?session=" + local_id

func _yapistir_bul() -> String:
	var adaylar: Array[String] = []
	var exe_dir := OS.get_executable_path().get_base_dir()
	if PlatformYol.mac():
		adaylar = [
			exe_dir.path_join("yapistir"),
			exe_dir.get_base_dir().path_join("Resources/yapistir"),
			ProjectSettings.globalize_path("res://tools/yapistir/yapistir"),
		]
	else:
		adaylar = [
			exe_dir.path_join("yapistir.exe"),
			ProjectSettings.globalize_path("res://tools/yapistir/yapistir.exe"),
		]
	for a in adaylar:
		if FileAccess.file_exists(a):
			return a
	return ""

## Yapıştırma yardımcısını başlatır (OS.create_process: bloklamaz). Bulunamazsa (ya da macOS'ta erişilebilirlik izni yoksa) false (yalnız pano).
func yapistir_baslat(hedef := "claude") -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if PlatformYol.mac():
		if not _mac_erisim_var_mi():
			return false
		var y_mac := _yapistir_bul()
		if y_mac == "":
			return false
		yapistir_pid = OS.create_process(y_mac, [hedef])
		yapistir_baslat_say += 1
		return yapistir_pid > 0
	if OS.get_name() != "Windows":
		return false
	var y := _yapistir_bul()
	if y == "":
		return false
	yapistir_pid = OS.create_process(y, [])
	yapistir_baslat_say += 1
	return yapistir_pid > 0

func _mudur_hedefi(mid: String) -> Dictionary:
	var m := _mudur_bul(mid)
	if m.is_empty():
		return {}
	var h = m.get("hedef", {})
	if h is Dictionary:
		return h
	return {}


func cevap_verilebilir(mid: String) -> bool:
	return bool(_mudur_hedefi(mid).get("cevap_verilebilir", false))


## Bildirim kartı ve menü için sağlayıcıdan bağımsız açılabilirlik.
func oturum_acilabilir(mid: String) -> bool:
	return bool(_mudur_hedefi(mid).get("acilabilir", false))

var oturum_ac_say := 0   ## kart tıklamasıyla açılan oturum sayısı (test)

## Bildirim kartına tıklama: yalnız oturumu açar (detaydaki "Oturumu aç" ile aynı yol; pano/yapıştırma yok). Olay/veri turu çağırmaz.
func oturum_ac_karttan(mid: String) -> bool:
	oturum_ac_say += 1
	return oturum_ac(mid, "")

static func _kabuk_tirnak(s: String) -> String:
	return "'" + String(s).replace("'", "'\"'\"'") + "'"


## CLI hedeflerini macOS'ta Terminal'de, diğer platformlarda doğrudan argüman dizisiyle açar.
## Oturum dosyasından okunan komut ÇALIŞTIRILMAZ; hedef stratejisi ve komut yolu uygulama/ayar tarafındandır.
func _cli_oturum_ac(h: Dictionary) -> bool:
	var komut := String(h.get("komut", ""))
	if komut == "" or not FileAccess.file_exists(komut):
		return false
	var args: Array = h.get("args", [])
	var cwd := String(h.get("cwd", ""))
	if cwd.contains("\n") or cwd.contains("\r") or cwd.to_utf8_buffer().has(0):
		return false
	for a in args:
		var s := String(a)
		if s.contains("\n") or s.contains("\r") or s.to_utf8_buffer().has(0):
			return false
	son_oturum_komut = komut
	if OS.get_name() == "macOS":
		var parcalar: Array[String] = [_kabuk_tirnak(komut)]
		for a in args:
			parcalar.append(_kabuk_tirnak(String(a)))
		var satir := " ".join(parcalar)
		if cwd != "":
			satir = "cd " + _kabuk_tirnak(cwd) + " && " + satir
		var ascript := "tell application \"Terminal\" to do script \"%s\"" % satir.replace("\\", "\\\\").replace("\"", "\\\"")
		return OS.create_process("/usr/bin/osascript", ["-e", ascript]) > 0
	return OS.create_process(komut, args) > 0


func oturum_ac(mid: String, metin: String) -> bool:
	var m := _mudur_bul(mid)
	var h := _mudur_hedefi(mid)
	var t := metin.strip_edges()
	var provider := String(m.get("provider", "claude"))
	var provider_ad := OturumAdaptor.gorunen_ad(provider)
	var strateji := String(h.get("strateji", "none"))
	var url := String(h.get("url", ""))
	var acilabilir := bool(h.get("acilabilir", false))
	claude_gonder_say += 1
	son_claude_url = url if provider == "claude" else ""
	son_claude_metin = t
	son_oturum_komut = ""
	var yapistirildi := false
	var acildi := false
	if not test:
		if t != "":
			DisplayServer.clipboard_set(metin)
		if strateji in ["claude_desktop", "codex_desktop", "opencode_desktop", "antigravity_desktop"] and url != "":
			acildi = OS.shell_open(url) == OK
		elif strateji.ends_with("_cli") and acilabilir:
			acildi = _cli_oturum_ac(h)
		if t != "" and acildi and bool(h.get("otomatik_yapistir", false)) and otomatik_yapistir:
			yapistirildi = yapistir_baslat(provider)
	elif acilabilir:
		acildi = true
	var ipucu := ""
	if not acilabilir:
		ipucu = Dil.t("Bu oturum %s içinde açılamıyor.") % provider_ad
	elif t == "":
		ipucu = Dil.t("%s oturumu açılıyor.") % provider_ad
	elif yapistirildi or (test and bool(h.get("otomatik_yapistir", false))):
		ipucu = Dil.t("Panoya kopyalandı, %s içine yapıştırılıyor. Olmazsa %s; göndermek için Enter.") % [provider_ad, PlatformYol.kisayol("V")]
	else:
		ipucu = Dil.t("Panoya kopyalandı · %s içinde %s, sonra Enter.") % [provider_ad, PlatformYol.kisayol("V")]
	if _geri_yol != null:
		_geri_yol.ipucu_goster(Dil.t("Overtime — oturum aç"), ipucu)
	return acilabilir and (acildi or test)


## Eski test/çağrılar için korunur; artık tüm sağlayıcıları destekler.
func claude_gonder(mid: String, metin: String) -> bool:
	return oturum_ac(mid, metin)

## Cevap yazma penceresi ("Adını değiştir…" gibi küçük, odak alan Window). Ctrl+Enter = gönder, Esc = kapat.
func cevap_ac(mid: String) -> void:
	var m := _mudur_bul(mid)
	if m.is_empty() or not cevap_verilebilir(mid):
		return
	var provider := String(m.get("provider", "claude"))
	var provider_ad := OturumAdaptor.gorunen_ad(provider)
	var claude_mi := provider == "claude"
	cevap_kapat()
	_cevap_mid = mid
	var w2 := Window.new()
	if claude_mi:
		w2.title = Dil.t("Claude'a cevap yaz")
	else:
		w2.title = Dil.t("%s oturumuna cevap yaz") % provider_ad
	w2.visible = false
	w2.size = Vector2i(360, 250)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	if claude_mi:
		et.text = Dil.t("Claude'a cevap · %s") % String(m.get("ad", m.get("title", "")))
	else:
		et.text = Dil.t("%s · %s") % [provider_ad, String(m.get("ad", m.get("title", "")))]
	et.position = Vector2(16, 10)
	et.size = Vector2(328, 22)
	et.clip_text = true
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var te := TextEdit.new()
	te.position = Vector2(14, 38)
	te.size = Vector2(332, 118)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.placeholder_text = Dil.t("Cevabını yaz…")
	te.add_theme_font_override("font", Yazi.font())
	te.add_theme_font_size_override("font_size", 14)
	te.add_theme_color_override("font_color", Color.WHITE)
	te.add_theme_color_override("caret_color", Color.WHITE)
	te.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	te.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	te.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed:
			if ev.keycode == KEY_ESCAPE:
				te.accept_event()
				cevap_kapat()
			elif (ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER) and (ev.ctrl_pressed or ev.meta_pressed):   # macOS: Cmd+Enter
				te.accept_event()
				cevap_onayla(te.text))
	pn.add_child(te)
	var ip := Label.new()
	if claude_mi:
		ip.text = Dil.t("%s: panoya kopyala ve Claude'da aç · Esc: vazgeç") % PlatformYol.kisayol("Enter")
	else:
		ip.text = Dil.t("%s: panoya kopyala ve %s oturumunu aç · Esc: vazgeç") % [PlatformYol.kisayol("Enter"), provider_ad]
	ip.position = Vector2(16, 160)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	var ip2 := Label.new()
	ip2.text = Dil.t("Enter'a Overtime basmaz: göndermeyi sen onaylarsın.")
	ip2.position = Vector2(16, 176)
	ip2.add_theme_font_override("font", Yazi.font())
	ip2.add_theme_font_size_override("font_size", 11)
	ip2.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip2)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Gönder") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 172, 202)
		b.size = Vector2(160, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): cevap_onayla(te.text))
		else:
			b.pressed.connect(cevap_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			cevap_kapat())
	w2.close_requested.connect(cevap_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 200)
	if DisplayServer.get_name() != "headless":
		pos = get_window().position + Vector2i(int(30.0 * olcek), int(200.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 364), clampi(pos.y, ur.position.y + 4, ur.end.y - 254))
	w2.position = pos
	w2.show()
	_cevap_w = w2
	_cevap_te = te
	te.grab_focus.call_deferred()

func cevap_onayla(metin: String) -> void:
	var mid := _cevap_mid
	if metin.strip_edges() == "":
		return   # boş cevap gönderilmez; pencere açık kalır
	cevap_kapat()
	oturum_ac(mid, metin)

func cevap_kapat() -> void:
	if _cevap_w != null and is_instance_valid(_cevap_w):
		_cevap_w.queue_free()
	_cevap_w = null
	_cevap_te = null

# ---------------------------------------------------------------- ad değiştirme (odak alan tek yer)
var _isim_le: LineEdit = null
var _isim_bolum := ""
var _isim_anahtar := ""

func _kat_adi_of(mid: String) -> String:
	for f in _veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid:
				return String(f.get("name", ""))
	return ""

func _isim_stil(renk: Color, kenar: Color, kose := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.set_corner_radius_all(kose)
	sb.set_border_width_all(1)
	sb.border_color = kenar
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

## Küçük metin kutusu (ayrı, odak alabilen pencere). wid boşsa müdürün (şirketin) adı, doluysa çalışan tipinin adı.
func isim_degistir_ac(mid: String, wid := "") -> void:
	var m := _mudur_bul(mid)
	if m.is_empty():
		return
	isim_kapat()
	var mevcut := ""
	var aciklama := ""
	if wid == "":
		_isim_bolum = "mudur"
		_isim_anahtar = _kat_adi_of(mid)
		mevcut = String(m.get("temel_ad", m.get("ad", "")))
		aciklama = Dil.t("Müdürün adı · %s") % _isim_anahtar
	else:
		var w := {}
		for x in m.get("workers", []):
			if String(x.get("id", "")) == wid:
				w = x
		if w.is_empty():
			return
		_isim_bolum = "isci"
		_isim_anahtar = Isimler.isci_anahtar(String(w.get("type", "")))
		mevcut = String(w.get("ad", ""))
		aciklama = Dil.t("Çalışanın adı · %s") % Sprites.unvan(String(w.get("type", "")))
	var w2 := Window.new()
	w2.title = Dil.t("Overtime · Adını değiştir")
	w2.visible = false
	w2.size = Vector2i(320, 142)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	et.text = aciklama
	et.position = Vector2(16, 10)
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var le := LineEdit.new()
	le.text = mevcut
	le.position = Vector2(14, 38)
	le.size = Vector2(292, 34)
	le.max_length = 28
	le.select_all_on_focus = true
	le.add_theme_font_override("font", Yazi.font())
	le.add_theme_font_size_override("font_size", 16)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("caret_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	le.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	le.text_submitted.connect(func(t: String): isim_onayla(t))
	le.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			isim_kapat())
	pn.add_child(le)
	var ip := Label.new()
	ip.text = Dil.t("Enter: kaydet · Esc: vazgeç · boş bırak: varsayılan ad")
	ip.position = Vector2(16, 76)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Tamam") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 152, 98)
		b.size = Vector2(140, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): isim_onayla(le.text))
		else:
			b.pressed.connect(isim_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			isim_kapat())
	w2.close_requested.connect(isim_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 220)
	if DisplayServer.get_name() != "headless":
		var win := get_window()
		pos = win.position + Vector2i(int(60.0 * olcek), int(220.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 324), clampi(pos.y, ur.position.y + 4, ur.end.y - 146))
	w2.position = pos
	w2.show()
	_isim_w = w2
	_isim_le = le
	le.grab_focus.call_deferred()

func isim_onayla(metin: String) -> void:
	if _isim_anahtar == "":
		isim_kapat()
		return
	Isimler.kaydet(_ayar_yol, _isim_bolum, _isim_anahtar, metin)
	isim_kapat()
	veri_ver(_veri)

## v10.2: "Rolü değiştir…": müdürün şerit etiketi (kullanıcı katmanı; OFIS_TEST'te test dosyası). Boş = otomatik.
func rol_degistir_ac(mid: String) -> void:
	var m := _mudur_bul(mid)
	var lid := String(m.get("local_id", ""))
	if m.is_empty() or lid == "":
		return
	_metin_ac(Dil.t("Overtime · Rolü değiştir"), Dil.t("Rolü değiştir"), String(m.get("serit", "")), Dil.t("Boş bırak: otomatik"),
			func(t: String): rol_kaydet(lid, t))

func rol_kaydet(local_id: String, etiket: String) -> void:
	Okuyucu.serit_kaydet(local_id, etiket.strip_edges())   # AyarKaynak.surum++ -> okuyucu.tara() ayarı tazeler
	veri_ver(_veri)

func isim_kapat() -> void:
	if _isim_w != null and is_instance_valid(_isim_w):
		_isim_w.queue_free()
	_isim_w = null
	_isim_le = null
	_isim_anahtar = ""

# ---------------------------------------------------------------- v9.6: kat / oturum düzenleme menüleri + metin penceresi
func _ipucu(baslik: String, metin: String) -> void:
	if _geri_yol != null:
		_geri_yol.ipucu_goster(baslik, metin)

## Genel küçük metin penceresi ("Adını değiştir…" gibi: odak alan Window, Enter/Esc). cb(metin) onayda çağrılır.
func _metin_ac(pencere_baslik: String, aciklama: String, ilk: String, ipucu: String, cb: Callable) -> void:
	_metin_kapat()
	_metin_cb = cb
	var w2 := Window.new()
	w2.title = pencere_baslik
	w2.visible = false
	w2.size = Vector2i(320, 142)
	w2.borderless = true
	w2.unresizable = true
	w2.exclusive = false
	w2.always_on_top = _ust_uygula_mi()
	w2.transparent = false
	var pn := Panel.new()
	pn.set_anchors_preset(Control.PRESET_FULL_RECT)
	pn.add_theme_stylebox_override("panel", _isim_stil(Yazi.KOYU, Color("ffd24a"), 12))
	w2.add_child(pn)
	var et := Label.new()
	et.text = aciklama
	et.position = Vector2(16, 10)
	et.add_theme_font_override("font", Yazi.font())
	et.add_theme_font_size_override("font_size", 14)
	et.add_theme_color_override("font_color", Color("ffd24a"))
	pn.add_child(et)
	var le := LineEdit.new()
	le.text = ilk
	le.position = Vector2(14, 38)
	le.size = Vector2(292, 34)
	le.max_length = 28
	le.select_all_on_focus = true
	le.add_theme_font_override("font", Yazi.font())
	le.add_theme_font_size_override("font_size", 16)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("caret_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", _isim_stil(Color("0e1220"), Color(1, 1, 1, 0.4)))
	le.add_theme_stylebox_override("focus", _isim_stil(Color("0e1220"), Color("ffd24a")))
	le.text_submitted.connect(func(t: String): metin_onayla(t))
	le.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_metin_kapat())
	pn.add_child(le)
	var ip := Label.new()
	ip.text = ipucu
	ip.position = Vector2(16, 76)
	ip.add_theme_font_override("font", Yazi.font())
	ip.add_theme_font_size_override("font_size", 11)
	ip.add_theme_color_override("font_color", Color("b8c2dc"))
	pn.add_child(ip)
	for i in 2:
		var b := Button.new()
		b.text = Dil.t("Tamam") if i == 0 else Dil.t("Vazgeç")
		b.position = Vector2(14 + i * 152, 98)
		b.size = Vector2(140, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Yazi.font())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Yazi.MUREKKEP if i == 0 else Color.WHITE)
		var bg := Color("ffd23f") if i == 0 else Color("2a3358")
		b.add_theme_stylebox_override("normal", _isim_stil(bg, Color(1, 1, 1, 0.3)))
		b.add_theme_stylebox_override("hover", _isim_stil(bg.lightened(0.15), Color.WHITE))
		b.add_theme_stylebox_override("pressed", _isim_stil(bg.darkened(0.15), Color.WHITE))
		if i == 0:
			b.pressed.connect(func(): metin_onayla(le.text))
		else:
			b.pressed.connect(_metin_kapat)
		pn.add_child(b)
	w2.window_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_metin_kapat())
	w2.close_requested.connect(_metin_kapat)
	get_tree().root.add_child(w2)
	var ur := DisplayServer.screen_get_usable_rect()
	var pos := Vector2i(80, 220)
	if DisplayServer.get_name() != "headless":
		pos = get_window().position + Vector2i(int(60.0 * olcek), int(220.0 * olcek))
	if not test:
		pos = Vector2i(clampi(pos.x, ur.position.x + 4, ur.end.x - 324), clampi(pos.y, ur.position.y + 4, ur.end.y - 146))
	w2.position = pos
	w2.show()
	_metin_w = w2
	_metin_le = le
	le.grab_focus.call_deferred()

func metin_onayla(metin: String) -> void:
	var cb := _metin_cb
	_metin_kapat()
	if cb.is_valid():
		cb.call(metin)

func _metin_kapat() -> void:
	if _metin_w != null and is_instance_valid(_metin_w):
		_metin_w.queue_free()
	_metin_w = null
	_metin_le = null
	_metin_cb = Callable()

# ---------------------------------------------------------------- v10.4 E6: hook köprüsü (isteğe bağlı; ayrıntı VERI_SOZLESMESI.md)
var _hook: HookKopru = null
var _hook_acik := false                 ## önbellek: ayar dosyası yalnız açılışta ve açma/kapama anında okunur (kapalıyken 1 sn'lik yoklama yok)
var _hook_t := 0.0
var hook_olay_say := 0                   ## test: köprüden kart olarak dağıtılan olay sayısı
var son_hook_olay: Dictionary = {}       ## test
var hook_son_hata := ""                  ## test: son hata metni (AcceptDialog'da gösterilen)

func _hook_durum_oku() -> bool:
	if test and OS.get_environment("OFIS_HOOK_ACIK") == "1":
		return true   # test kancası (yalnız OFIS_TEST'te): köprü açık sayılır, settings.json'a dokunulmaz
	return HookKopru.acik_mi()

func hook_acik_mi() -> bool:
	return _hook_acik

func _hook_yokla() -> void:
	if _hook == null:
		return
	for h in _hook.oku(Time.get_unix_time_from_system()):
		_hook_olay(h)

## Köprüden gelen olay: mevcut bildirim kartı yolu (tür "izin"). Müdür okuyucu verisinden id == sid ile bulunur; yoksa kat "" ve ad = cwd son klasörü.
func _hook_olay(h: Dictionary) -> Dictionary:
	var sid := String(h.get("sid", ""))
	var kat := ""
	var ad := ""
	var baslik := ""
	var bulundu := false
	if sid != "":
		for f in _veri.get("floors", []):
			for m in f.get("managers", []):
				if String(m.get("id", "")) == sid and not bulundu:
					bulundu = true
					kat = String(f.get("name", ""))
					ad = String(m.get("ad", ""))
					baslik = String(m.get("title", ""))
	if not bulundu:
		ad = String(h.get("cwd", "")).replace("\\", "/").trim_suffix("/").get_file()
	var arac := String(h.get("arac", ""))
	var metin := (Dil.t("İzin istiyor: %s") % arac) if arac != "" else Dil.t("İzin istiyor")
	var ozet := String(h.get("ozet", ""))
	if ozet != "":
		metin += " · " + ozet
	var now := Time.get_unix_time_from_system()
	var e := {"tur": "izin", "ad": ad, "kat": kat, "baslik": baslik, "mid": sid, "durum": "waiting", "guncel_is": "", "soru": "", "secenekler": [],
		"recap": "", "zaman": now, "simdi": now, "metin": metin, "arac_ad": arac}
	hook_olay_say += 1
	son_hook_olay = e
	if bool(bildir.get("izin", true)):
		_olay_dagit(e)
	return e

## Tepsi: "Hook köprüsü: izin istemi kartı". YALNIZ kullanıcı tıklamasıyla; önce ne yazılacağı gösterilir, onayla uygulanır.
func hook_kopru_tikla() -> void:
	if not HookKopru.desteklenir() and not test:
		return
	if _hook_w != null and is_instance_valid(_hook_w):
		return
	var kapatiyor := HookKopru.acik_mi()   # gerçek durum ayar dosyasından
	var on := HookKopru.onizle_kapat() if kapatiyor else HookKopru.onizle_ac()
	if String(on.get("hata", "")) != "":
		hook_hata_goster(String(on["hata"]))
		return
	var gov := VBoxContainer.new()
	gov.custom_minimum_size = Vector2(600, 400)
	gov.add_theme_constant_override("separation", 8)
	var ust := Label.new()
	ust.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ust.custom_minimum_size = Vector2(600, 0)
	var yol := String(on["yol"])
	if kapatiyor:
		ust.text = Dil.t("Dosya: %s\nKaldırılacak girdiler (yalnız Overtime'ın işaretli hook'ları):") % yol
	else:
		ust.text = Dil.t("Dosya: %s\nEklenecek girdiler (var olan içerik korunur; yedek alınır):") % yol
	gov.add_child(ust)
	var te := TextEdit.new()
	te.text = String(on["eklenecek_metin"])
	te.editable = false
	te.size_flags_vertical = Control.SIZE_EXPAND_FILL
	te.custom_minimum_size = Vector2(600, 240)
	te.add_theme_font_size_override("font_size", 12)
	gov.add_child(te)
	var alt := Label.new()
	alt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alt.custom_minimum_size = Vector2(600, 0)
	if kapatiyor:
		alt.text = Dil.t("Dosya sizden sonra değişmediği için yedekten bayt bayt geri yüklenecek.") if bool(on.get("geri_yukle", false)) else Dil.t("Dosyayı siz de değiştirdiğiniz için yalnız Overtime'ın girdileri çıkarılacak; diğer içeriğe dokunulmaz.")
	else:
		alt.text = Dil.t("Claude Code yeni oturumlarda ya da dosya izleyicisiyle algılar.") + "\n" + Dil.t("Hook'lar yalnız gözlemcidir: izin kararına karışmaz, hiçbir şey yazdırmaz.")
	gov.add_child(alt)
	var dlg := ConfirmationDialog.new()
	dlg.title = Dil.t("Overtime · Hook köprüsü")
	dlg.dialog_text = ""
	dlg.ok_button_text = Dil.t("Kaldır") if kapatiyor else Dil.t("Ekle")
	dlg.cancel_button_text = Dil.t("Vazgeç")
	dlg.exclusive = false
	dlg.add_child(gov)
	dlg.confirmed.connect(func(): hook_onayla(kapatiyor))
	dlg.canceled.connect(hook_diyalog_kapat)
	dlg.close_requested.connect(hook_diyalog_kapat)
	get_tree().root.add_child(dlg)
	_hook_w = dlg
	odak_al()
	dlg.popup_centered(Vector2i(640, 470))
	if test:
		dlg.position += test_ofset()

func hook_diyalog_kapat() -> void:
	if _hook_w != null and is_instance_valid(_hook_w):
		_hook_w.queue_free()
	_hook_w = null

## "Ekle" / "Kaldır" onayı. Hata -> AcceptDialog, dosyaya dokunulmaz.
func hook_onayla(kapat: bool) -> void:
	hook_diyalog_kapat()
	var h := HookKopru.kapat() if kapat else HookKopru.ac()
	if h != "":
		hook_hata_goster(h)
		return
	_hook_acik = not kapat
	_hook_t = 0.0

func hook_hata_goster(metin: String) -> void:
	hook_son_hata = metin
	var ad := AcceptDialog.new()
	ad.title = Dil.t("Overtime · Hook köprüsü")
	ad.dialog_text = metin
	ad.ok_button_text = Dil.t("Tamam")
	ad.exclusive = false
	ad.confirmed.connect(ad.queue_free)
	ad.canceled.connect(ad.queue_free)
	get_tree().root.add_child(ad)
	ad.popup_centered(Vector2i(480, 160))
	if test:
		ad.position += test_ofset()
