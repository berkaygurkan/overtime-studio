extends Node2D
## 8-bit ofis binası: bina görünümü + kat görünümü. Her şey 180x270 mantıksal piksel içinde çizilir.
## Veri: veri_saglayici (Callable -> Dictionary, bkz. VERI_SOZLESMESI.md), 2 sn'de bir _veri_al() ile çağrılır.

const W := 180
const H := 270
const ROOF_H := 36
const FLOOR_H := 44
const MAX_FLOORS := 5
const HEADER_H := 17
const BTN_MIN := Rect2(158, 3, 9, 9)
const BTN_CLOSE := Rect2(169, 3, 9, 9)
const BTN_BACK := Rect2(2, 2, 34, 12)
const ROOM_X := 13
const WORK_X := 69
const BG := Color("1b1426")
const PANEL := Color("2a2140")

var veri_saglayici: Callable
var otomatik_konum := true

var view := "bina"
var kat_idx := -1
var bina_scroll := 0
var kat_scroll := 0.0

var _veri := {"now": 0.0, "floors": []}
var _floors: Array = []
var _frame := 0
var _has_anim := false
var _last_minute := -1
var _mouse := Vector2(-100, -100)
var _hover_rects: Array = []   # [{r: Rect2, w: Dictionary}]
var _hover_w = null
var _kat_max_scroll := 0.0
var _drag := false
var _drag_off := Vector2i.ZERO
var _font: Font
var _memo := {}

func _init() -> void:
	# Gerçek veri: etkin sağlayıcılar (salt okunur). OFIS_ORNEK=1 ise sabit örnek model (test/ekran görüntüsü).
	if OS.get_environment("OFIS_ORNEK") == "1":
		veri_saglayici = Callable(self, "_varsayilan_veri")
	else:
		var ok := CokluOkuyucu.new()
		veri_saglayici = func() -> Dictionary: return ok.tara()

func _ready() -> void:
	_font = ThemeDB.fallback_font
	if otomatik_konum and DisplayServer.get_name() != "headless":
		var ur := DisplayServer.screen_get_usable_rect()
		var ws := DisplayServer.window_get_size()
		DisplayServer.window_set_position(ur.position + ur.size - ws - Vector2i(10, 10))
	var t_anim := Timer.new()
	t_anim.wait_time = 1.0 / 6.0
	t_anim.timeout.connect(_anim_tick)
	add_child(t_anim)
	t_anim.start()
	var t_data := Timer.new()
	t_data.wait_time = 2.0
	t_data.timeout.connect(_yenile)
	add_child(t_data)
	t_data.start()
	_yenile()

# ------------------------------------------------------------------ veri
func _varsayilan_veri() -> Dictionary:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## Tek giriş noktası: veri sağlayıcıyı çağırır. Geçersiz sonuçta son iyi veriyi korur.
func _veri_al() -> Dictionary:
	if veri_saglayici.is_valid():
		var d = veri_saglayici.call()
		if d is Dictionary and d.has("floors"):
			return d
	return _veri

func _yenile() -> void:
	_veri = _veri_al()
	_floors = _veri.get("floors", [])
	if view == "kat" and kat_idx >= _floors.size():
		bina_ac()
	bina_scroll = clampi(bina_scroll, 0, maxi(0, _floors.size() - MAX_FLOORS))
	queue_redraw()

# ------------------------------------------------------------------ görünüm geçişi (public)
func kat_ac(index: int) -> void:
	if index < 0 or index >= _floors.size():
		return
	view = "kat"
	kat_idx = index
	kat_scroll = 0.0
	_hover_w = null
	queue_redraw()

func bina_ac() -> void:
	view = "bina"
	kat_idx = -1
	_hover_w = null
	queue_redraw()

## Fare konumunu (mantıksal piksel) simüle eder; ekran görüntüsü aracı kullanır.
func hover_at(p: Vector2) -> void:
	_mouse = p
	_guncelle_hover()
	queue_redraw()

func _guncelle_hover() -> void:
	var yeni = null
	if view == "kat":
		for h in _hover_rects:
			if h.r.has_point(_mouse):
				yeni = h.w
				break
	if not is_same(yeni, _hover_w):
		_hover_w = yeni
		queue_redraw()

# ------------------------------------------------------------------ animasyon saati
func _anim_tick() -> void:
	_frame += 1
	var minute := int(Time.get_unix_time_from_system() / 60.0)
	if _has_anim or minute != _last_minute:
		_last_minute = minute
		queue_redraw()

# ------------------------------------------------------------------ girdi
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_mouse = ev.position
		if _drag:
			DisplayServer.window_set_position(DisplayServer.mouse_get_position() - _drag_off)
		else:
			_guncelle_hover()
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_press(ev.position)
			else:
				_drag = false
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(-1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and view == "kat":
			bina_ac()

func _wheel(dir: int) -> void:
	if view == "bina":
		bina_scroll = clampi(bina_scroll + dir, 0, maxi(0, _floors.size() - MAX_FLOORS))
	else:
		kat_scroll = clampf(kat_scroll + dir * 16.0, 0.0, _kat_max_scroll)
	_guncelle_hover()
	queue_redraw()

func _press(p: Vector2) -> void:
	if BTN_MIN.has_point(p):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		return
	if BTN_CLOSE.has_point(p):
		get_tree().quit()
		return
	if view == "kat":
		if BTN_BACK.has_point(p):
			bina_ac()
		elif p.y < HEADER_H:
			_drag_basla()
		return
	var nvis := mini(_floors.size(), MAX_FLOORS)
	if p.y < ROOF_H or p.y >= ROOF_H + nvis * FLOOR_H:
		_drag_basla()
	else:
		kat_ac(bina_scroll + int((p.y - ROOF_H) / FLOOR_H))

func _drag_basla() -> void:
	_drag = true
	_drag_off = DisplayServer.mouse_get_position() - DisplayServer.window_get_position()

# ------------------------------------------------------------------ çizim yardımcıları
func _spr(tex: Texture2D, x: float, y: float, mod := Color.WHITE) -> void:
	draw_texture(tex, Vector2(roundf(x), roundf(y)), mod)

func _rect(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(x, y, w, h), col)

func _fit(s: String, size: int, maxw: float) -> String:
	if maxw <= 0.0 or _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= maxw:
		return s
	var key := "f|%s|%d|%d" % [s, size, int(maxw)]
	if _memo.has(key):
		return _memo[key]
	var t := s
	while t.length() > 1 and _font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > maxw:
		t = t.substr(0, t.length() - 1)
	t = t.strip_edges() + "…"
	if _memo.size() > 600:
		_memo.clear()
	_memo[key] = t
	return t

func _wrap(s: String, size: int, maxw: float, max_lines: int) -> Array:
	var key := "w|%s|%d|%d|%d" % [s, size, int(maxw), max_lines]
	if _memo.has(key):
		return _memo[key]
	var all: Array = []
	var cur := ""
	for word in s.split(" ", false):
		var cand: String = word if cur == "" else cur + " " + word
		if cur == "" or _tw(cand, size) <= maxw:
			cur = cand
		else:
			all.append(cur)
			cur = word
	if cur != "":
		all.append(cur)
	var lines: Array = []
	for i in mini(all.size(), max_lines):
		lines.append(all[i])
	if all.size() > max_lines:
		lines[max_lines - 1] = _fit(String(" ").join(all.slice(max_lines - 1)) + " …", size, maxw)
	for i in lines.size():
		lines[i] = _fit(lines[i], size, maxw)
	if _memo.size() > 600:
		_memo.clear()
	_memo[key] = lines
	return lines

func _t(x: float, y: float, s: String, size: int, col: Color, maxw := 0.0) -> float:
	var txt := _fit(s, size, maxw)
	draw_string(_font, Vector2(roundf(x), roundf(y + _font.get_ascent(size))), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _tw(s: String, size: int) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _tr(xr: float, y: float, s: String, size: int, col: Color) -> void:
	_t(xr - _tw(s, size), y, s, size, col)

func _fmt_dur(sec: float) -> String:
	var s := int(maxf(sec, 0.0))
	if s < 60:
		return "%d sn" % s
	if s < 3600:
		return "%d dk" % (s / 60)
	return "%d sa %d dk" % [s / 3600, (s % 3600) / 60]

func _durum_etiketi(state: String) -> String:
	match state:
		"working": return "Çalışıyor"
		"delegating": return "İşçileri izliyor"
		"waiting": return "SENİ BEKLİYOR"
		"idle": return "Boşta"
		"away": return "Eve gitti"
	return state

func _durum_renk(state: String) -> Color:
	match state:
		"working": return Sprites.renk("G")
		"delegating": return Sprites.renk("B")
		"waiting": return Sprites.renk("y")
		"idle": return Sprites.renk("E")
	return Sprites.renk("k")

func _isci_etiketi(state: String) -> String:
	match state:
		"working": return "Çalışıyor"
		"done": return "Bitti"
		"stale": return "Uyukluyor"
	return state

func _isci_renk(state: String) -> Color:
	match state:
		"working": return Sprites.renk("g")
		"stale": return Sprites.renk("b")
	return Sprites.renk("e")

# ------------------------------------------------------------------ ana çizim
func _draw() -> void:
	_has_anim = false
	_hover_rects.clear()
	draw_rect(Rect2(0, 0, W, H), BG)
	if view == "kat" and kat_idx >= 0 and kat_idx < _floors.size():
		_draw_kat(_floors[kat_idx])
	else:
		_draw_bina()

# ================================================================== BİNA
func _gosterilecek_muduler(f: Dictionary) -> Array:
	var ms: Array = f.get("managers", [])
	var res: Array = ms.slice(0, 2)
	var has_wait := false
	for m in res:
		if m.get("state", "") == "waiting":
			has_wait = true
	if not has_wait:
		for m in ms.slice(2):
			if m.get("state", "") == "waiting":
				res.resize(1)
				res.append(m)
				break
	return res

func _draw_bina() -> void:
	# yıldızlar
	for i in 18:
		var sx := (i * 53 + 11) % W
		var sy := (i * 17 + 3) % (ROOF_H - 4)
		_rect(sx, sy, 1, 1, Sprites.renk("e") if i % 3 else Sprites.renk("y"))
	# çatı
	_rect(0, 29, W, 7, Sprites.renk("E"))
	_rect(0, 29, W, 1, Sprites.renk("e"))
	_rect(0, 35, W, 1, Sprites.renk("k"))
	_rect(142, 22, 6, 8, Sprites.renk("n"))
	_rect(142, 22, 6, 1, Sprites.renk("k"))
	_spr(Sprites.tabela(96, 22, "B"), 4, 7)
	_t(9, 9, "OFİS", 12, Sprites.renk("y"))
	var td := Time.get_time_dict_from_system()
	_tr(96, 12, "%02d:%02d" % [td.hour, td.minute], 8, Sprites.renk("w"))
	var bekleyen := 0
	for f in _floors:
		for m in f.get("managers", []):
			if m.get("state", "") == "waiting":
				bekleyen += 1
	if bekleyen > 0:
		_spr(Sprites.unlem(), 108, 8 - _ziplama())
		_t(117, 9, str(bekleyen), 8, Sprites.renk("y"))
		_has_anim = true
	_draw_butonlar()

	var nvis := mini(_floors.size(), MAX_FLOORS)
	if nvis == 0:
		_tc(W / 2.0, 130, "Henüz kat yok", 8, Sprites.renk("e"))
	for i in nvis:
		_draw_floor(_floors[bina_scroll + i], ROOF_H + i * FLOOR_H)
	# zemin şeridi
	var gy := ROOF_H + nvis * FLOOR_H
	if gy < H:
		_rect(0, gy, W, H - gy, PANEL)
		_rect(0, gy, W, 1, Sprites.renk("k"))
		for x in range(4, W, 14):
			_rect(x, gy + 6, 7, 1, Sprites.renk("E"))
	if _floors.size() > MAX_FLOORS and gy + 8 < H:
		_tc(W / 2.0, gy + 2, "%d–%d / %d  (tekerlek)" % [bina_scroll + 1, bina_scroll + nvis, _floors.size()], 6, Sprites.renk("e"))

func _tc(xc: float, y: float, s: String, size: int, col: Color) -> void:
	_t(xc - _tw(s, size) / 2.0, y, s, size, col)

func _draw_butonlar() -> void:
	for b in [BTN_MIN, BTN_CLOSE]:
		_spr(Sprites.tabela(9, 9, "E"), b.position.x, b.position.y)
	_rect(BTN_MIN.position.x + 2, BTN_MIN.position.y + 6, 5, 1, Sprites.renk("w"))
	var c := BTN_CLOSE.position
	for i in 5:
		_rect(c.x + 2 + i, c.y + 2 + i, 1, 1, Sprites.renk("w"))
		_rect(c.x + 6 - i, c.y + 2 + i, 1, 1, Sprites.renk("w"))

func _ziplama() -> int:
	return int(roundf(absf(sin(_frame * 0.9)) * 2.0))

func _draw_floor(f: Dictionary, y0: int) -> void:
	var lit: bool = f.get("lit", false)
	var dim := Color(1.0, 0.93, 0.72) if lit else Color(0.27, 0.31, 0.5)
	var cm := Color.WHITE if lit else Color(0.5, 0.55, 0.78)
	draw_texture_rect(Sprites.duvar(), Rect2(0, y0 + 1, W, 37), true, dim)
	draw_texture_rect(Sprites.zemin(), Rect2(0, y0 + 38, W, 6), true, dim)
	_rect(0, y0, W, 1, Sprites.renk("k"))
	_rect(0, y0, 1, FLOOR_H, Sprites.renk("k"))
	_rect(W - 1, y0, 1, FLOOR_H, Sprites.renk("k"))
	_spr(Sprites.asansor(), 2, y0 + 17, dim)

	var ms := _gosterilecek_muduler(f)
	var ws: Array = []
	var all_ws: Array = []
	for m in f.get("managers", []):
		for w in m.get("workers", []):
			all_ws.append(w)
	# çalışanlar önce, bitenler sonra; en fazla 4 masa
	all_ws.sort_custom(func(a, b): return (0 if a.state == "working" else 1) < (0 if b.state == "working" else 1))
	ws = all_ws.slice(0, 4)

	# pencereler (işçi alanı üstü)
	for k in 4:
		_spr(Sprites.pencere(not lit), WORK_X + 27 * k + 7, y0 + 11, dim)

	# kat tabelası + plan
	var plan_m: Dictionary = {}
	for m in ms:
		if int(m.get("plan_total", 0)) > 0:
			plan_m = m
			break
	if plan_m.is_empty():
		for m in f.get("managers", []):
			if int(m.get("plan_total", 0)) > 0:
				plan_m = m
				break
	_spr(Sprites.tabela(53, 12, "B"), ROOM_X, y0 + 2, cm)
	var name_w := 49.0
	var tcol := Sprites.renk("w") * cm
	if not plan_m.is_empty():
		var ptxt := "%d/%d" % [int(plan_m.plan_done), int(plan_m.plan_total)]
		_tr(ROOM_X + 51, y0 + 3, ptxt, 6, Sprites.renk("y") * cm)
		name_w -= _tw(ptxt, 6) + 3.0
		var frac := float(plan_m.plan_done) / maxf(1.0, float(plan_m.plan_total))
		_rect(ROOM_X + 2, y0 + 11, 49, 1, Sprites.renk("E"))
		_rect(ROOM_X + 2, y0 + 11, roundf(49.0 * frac), 1, Sprites.renk("g") * cm)
	_t(ROOM_X + 3, y0 + 3, String(f.get("name", "?")), 6, tcol, name_w)

	# yönetici odası slotları
	for i in 2:
		var sx := ROOM_X + 26 * i
		if i < ms.size():
			_draw_mudur_slot(ms[i], sx, y0, lit)
		else:
			_spr(Sprites.bitki(), sx + 9, y0 + 29, dim)
	if f.get("managers", []).size() > 2:
		_t(ROOM_X + 40, y0 + 15, "+%d" % (f.managers.size() - 2), 6, Sprites.renk("e") * cm)
	# cam bölme
	_rect(66, y0 + 1, 1, 37, Sprites.renk("e") * cm)
	_rect(67, y0 + 1, 2, 37, Color(0.65, 0.85, 1.0, 0.22))

	# işçi masaları
	for k in 4:
		var wx := WORK_X + 27 * k
		if k < ws.size():
			_draw_isci_slot(ws[k], wx, y0, cm)
		elif k == ws.size():
			_spr(Sprites.bitki(), wx + 9, y0 + 29, dim)
	if all_ws.size() > 4:
		_spr(Sprites.tabela(15, 9, "E"), W - 17, y0 + 2)
		_t(W - 15, y0 + 3, "+%d" % (all_ws.size() - 4), 6, Sprites.renk("w"))

func _draw_mudur_slot(m: Dictionary, sx: int, y0: int, lit: bool) -> void:
	var st: String = m.get("state", "idle")
	var top := y0 + 34
	var cm := Color.WHITE if lit else Color(0.5, 0.55, 0.78)
	var mon := "kapali"
	match st:
		"working":
			_has_anim = true
			_spr(Sprites.karakter("mudur", "yaz", _frame), sx + 1, y0 + 23, cm)
			mon = "yaz"
		"idle":
			_has_anim = true
			_spr(Sprites.karakter("mudur", "bos", _frame / 4), sx + 1, y0 + 23, cm * Color(0.8, 0.8, 0.9))
		"delegating", "waiting":
			mon = "acik"
		_:
			cm = cm * Color(0.55, 0.55, 0.7)
	_spr(Sprites.masa(), sx, top, cm)
	_spr(Sprites.monitor(mon, _frame), sx + 16, top - 9, cm)
	if st == "delegating":
		_has_anim = true
		_spr(Sprites.karakter("mudur", "bos", _frame / 4), sx + 10, y0 + 24, cm)
		_spr(Sprites.uc_nokta(), sx + 12, y0 + 14)
	elif st == "waiting":
		_has_anim = true
		_spr(Sprites.karakter("mudur", "bos", _frame / 4), sx + 4, y0 + 24, cm)
		_spr(Sprites.unlem(), sx + 7, y0 + 14 - _ziplama())

func _draw_isci_slot(w: Dictionary, wx: int, y0: int, cm: Color) -> void:
	var role := Sprites.rol_of(String(w.get("type", "")))
	var st: String = w.get("state", "done")
	var top := y0 + 34
	var mon := "kapali"
	match st:
		"working":
			_has_anim = true
			_spr(Sprites.karakter(role, "yaz", _frame), wx + 1, y0 + 23, cm)
			mon = "yaz"
		"stale":
			_has_anim = true
			_spr(Sprites.karakter(role, "uyu", 0), wx + 1, y0 + 23, cm)
			_spr(Sprites.z(), wx + 11, y0 + 15 - (_frame / 3) % 2, cm)
		_:
			_spr(Sprites.karakter(role, "bos", 0), wx + 1, y0 + 23, cm)
	_spr(Sprites.masa(), wx, top, cm)
	_spr(Sprites.monitor(mon, _frame + wx), wx + 16, top - 9, cm)
	if st == "done":
		_spr(Sprites.kupa(), wx + 9, top - 4, cm)

# ================================================================== KAT
func _draw_kat(f: Dictionary) -> void:
	var y := float(HEADER_H + 3) - kat_scroll
	var managers: Array = f.get("managers", [])
	for m in managers:
		y = _draw_mudur_kutusu(m, y)
	_kat_max_scroll = maxf(0.0, (y + kat_scroll) - float(H) + 4.0)
	if managers.is_empty():
		_tc(W / 2.0, 60, "Bu katta oturum yok", 7, Sprites.renk("e"))
	# başlık (içeriğin üstüne)
	_rect(0, 0, W, HEADER_H, PANEL)
	_rect(0, HEADER_H - 1, W, 1, Sprites.renk("k"))
	_spr(Sprites.tabela(34, 12, "E"), BTN_BACK.position.x, BTN_BACK.position.y)
	_t(BTN_BACK.position.x + 5, BTN_BACK.position.y + 2, "< Geri", 7, Sprites.renk("w"))
	_tc(97, 4, _fit(String(f.get("name", "?")), 8, 112.0), 8, Sprites.renk("y"))
	_draw_butonlar()
	# kaydırma çubuğu
	if _kat_max_scroll > 0.0:
		var track := float(H - HEADER_H - 4)
		var bar := maxf(10.0, track * track / (track + _kat_max_scroll))
		var by := HEADER_H + 2 + (track - bar) * (kat_scroll / _kat_max_scroll)
		_rect(W - 2, by, 1, bar, Sprites.renk("e"))
	# alt bilgi kutusu (hover)
	if _hover_w != null:
		_draw_bilgi(_hover_w)

func _draw_mudur_kutusu(m: Dictionary, y: float) -> float:
	var x := 4.0
	var bw := 172.0
	var y_start := y
	var st: String = m.get("state", "idle")
	# içerik yüksekliğini önce hesapla (kutu arka planı için)
	var plan: Array = m.get("plan", [])
	var plan_n := mini(plan.size(), 5)
	var txt: String = String(m.get("recap", ""))
	if txt == "":
		txt = String(m.get("last_text", ""))
	var lines: Array = _wrap(txt, 6, bw - 10.0, 2) if txt != "" else []
	var workers: Array = m.get("workers", [])
	var rows := int(ceil(workers.size() / 2.0))
	var h := 3.0 + 9.0 + 10.0 + plan_n * 8.0 + (2.0 if plan_n > 0 else 0.0) + lines.size() * 7.0 + 3.0
	if rows > 0:
		h += rows * 27.0 + 2.0
	# arka plan
	_rect(x, y, bw, h, PANEL)
	draw_rect(Rect2(x + 0.5, y + 0.5, bw - 1.0, h - 1.0), Sprites.renk("E") if st != "waiting" else Sprites.renk("y"), false, 1.0)
	# müdür sprite'ı sağ üstte
	var anim := "bos"
	var fr := _frame / 4
	if st == "working":
		anim = "yaz"
		fr = _frame
		_has_anim = true
	_spr(Sprites.karakter("mudur", anim, fr), x + bw - 17, y + 2, Color.WHITE if st != "away" else Color(0.5, 0.5, 0.65))
	var cy := y + 3.0
	_t(x + 5, cy, String(m.get("title", "(adsız)")), 7, Sprites.renk("w"), bw - 28.0)
	cy += 9.0
	# durum etiketi
	var lab := _durum_etiketi(st)
	var lw := _tw(lab, 6) + 6.0
	_rect(x + 5, cy, lw, 8, _durum_renk(st))
	_t(x + 8, cy + 0.5, lab, 6, Sprites.renk("k") if st == "waiting" else Sprites.renk("w"))
	if st == "waiting":
		_has_anim = true
	var step := String(m.get("current_step", ""))
	if step != "" and plan_n == 0:
		_t(x + 5 + lw + 4, cy + 0.5, step, 6, Sprites.renk("e"), bw - lw - 16.0)
	cy += 10.0
	# plan listesi
	if plan_n > 0:
		var start := 0
		for i in plan.size():
			if plan[i].get("status", "") == "in_progress":
				start = clampi(i - 1, 0, maxi(0, plan.size() - 5))
				break
		for i in plan_n:
			var p: Dictionary = plan[start + i]
			var ps: String = p.get("status", "pending")
			var icon: Texture2D = Sprites.nokta()
			var col := Sprites.renk("w")
			if ps == "completed":
				icon = Sprites.tik()
				col = Sprites.renk("e")
			elif ps == "in_progress":
				icon = Sprites.oynat()
				col = Sprites.renk("y")
			_spr(icon, x + 6, cy + 1)
			_t(x + 14, cy, String(p.get("content", "")), 6, col, bw - 20.0)
			cy += 8.0
		cy += 2.0
	for l in lines:
		_t(x + 5, cy, String(l), 6, Sprites.renk("b"))
		cy += 7.0
	cy += 3.0
	# işçi masaları ızgarası
	if rows > 0:
		for i in workers.size():
			var cx := x + 3.0 + (i % 2) * 85.0
			var cyy := cy + (i / 2) * 27.0
			_draw_isci_hucre(workers[i], cx, cyy)
	return y_start + h + 4.0

func _draw_isci_hucre(w: Dictionary, x: float, y: float) -> void:
	var role := Sprites.rol_of(String(w.get("type", "")))
	var st: String = w.get("state", "done")
	var anim := "bos"
	var fr := 0
	match st:
		"working":
			anim = "yaz"
			fr = _frame
			_has_anim = true
		"stale":
			anim = "uyu"
	_rect(x, y, 84, 26, Color(1, 1, 1, 0.04))
	_hover_rects.append({"r": Rect2(x, y, 84, 26), "w": w})
	var hovered: bool = _hover_w != null and is_same(_hover_w, w)
	if hovered:
		draw_rect(Rect2(x + 0.5, y + 0.5, 83, 25), Sprites.renk("y"), false, 1.0)
	_spr(Sprites.karakter(role, anim, fr), x + 1, y + 1)
	# masa şeridi
	_rect(x, y + 15, 16, 2, Sprites.renk("o"))
	_rect(x, y + 17, 16, 3, Sprites.renk("n"))
	_rect(x, y + 20, 16, 1, Sprites.renk("k"))
	if st == "done":
		_spr(Sprites.kupa(), x + 9, y + 11)
	elif st == "stale":
		_spr(Sprites.z(), x + 11, y - 1 + (_frame / 3) % 2)
	# ünvan (en fazla 2 satır)
	var ul: Array = _wrap(Sprites.unvan(String(w.get("type", ""))), 6, 62.0, 2)
	var ty := y + 1.0
	for l in ul:
		_t(x + 20, ty, String(l), 6, Sprites.renk("w"))
		ty += 7.0
	# rozet + araç ikonu + durum
	var ry := y + 17.0
	_spr(Sprites.model_rozeti(String(w.get("model", ""))), x + 20, ry)
	var tx := x + 29.0
	if st == "working" and String(w.get("last_tool", "")) != "":
		_spr(Sprites.arac_ikonu(String(w.last_tool)), tx, ry)
		tx += 9.0
	_t(tx, ry + 0.5, _isci_etiketi(st), 6, _isci_renk(st), x + 84.0 - tx - 1.0)

func _draw_bilgi(w: Dictionary) -> void:
	var now := float(_veri.get("now", 0.0))
	var st: String = w.get("state", "done")
	var started := float(w.get("started", now))
	var dur := (now - started) if st == "working" else (float(w.get("last_active", now)) - started)
	var desc := String(w.get("desc", ""))
	var dl: Array = _wrap(desc, 6, 160.0, 2)
	var h := 4.0 + 8.0 + 7.0 * dl.size() + 8.0 + 8.0 + 3.0
	var y := H - h - 3.0
	_rect(3, y, 174, h, BG)
	draw_rect(Rect2(3.5, y + 0.5, 173, h - 1.0), Sprites.renk("y"), false, 1.0)
	var cy := y + 3.0
	_t(8, cy, Sprites.unvan(String(w.get("type", ""))), 6, Sprites.renk("y"), 164.0)
	cy += 7.0 + 1.0
	for l in dl:
		_t(8, cy, String(l), 6, Sprites.renk("w"))
		cy += 7.0
	var model := String(w.get("model", ""))
	_t(8, cy, "%s · %s · %d araç" % [model if model != "" else "?", _fmt_dur(dur), int(w.get("tool_count", 0))], 6, Sprites.renk("e"), 164.0)
	cy += 8.0
	var lt := String(w.get("last_tool", ""))
	_t(8, cy, "Son araç: %s" % (lt if lt != "" else "—"), 6, Sprites.renk("e"), 164.0)
