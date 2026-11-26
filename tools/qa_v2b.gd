extends SceneTree
## QA v2 (2. bölüm): küçültme/kapatma, arşiv kapanma, kart bayatlığı, kur() süresi, tıklama kenar durumları.
##   Godot --path . --position -4000,-4000 --script res://tools/qa_v2b.gd   (OFIS_ORNEK ayarlı OLMAMALI)
var app: Control
var cur := {"now": 1795600000.0, "floors": []}
var NOW := 1795600000.0

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _hareket(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p * 2.0
	ev.global_position = p * 2.0
	Input.parse_input_event(ev)
	await _bekle(0.15)

func _tikla(p: Vector2, buton: int = MOUSE_BUTTON_LEFT) -> void:
	for basili in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = p * 2.0
		ev.global_position = p * 2.0
		ev.button_index = buton
		ev.pressed = basili
		Input.parse_input_event(ev)
		await _bekle(0.05)
	await _bekle(0.5)

func W(id: String, st: String, ago := 600.0, tools := 7) -> Dictionary:
	return {"id": id, "type": "uygulayici", "desc": "iş " + id, "model": "sonnet", "state": st, "started": NOW - ago - 300.0, "last_active": NOW - 20.0 if st == "working" else NOW - ago, "tool_count": tools, "last_tool": "Bash"}

func M(id: String, title: String, st: String, ws: Array) -> Dictionary:
	return {"id": id, "title": title, "state": st, "last_active": NOW - 30.0, "plan": [], "plan_done": 0, "plan_total": 0, "current_step": "", "recap": "", "last_text": "x", "workers": ws}

func F(key: String, name: String, ms: Array) -> Dictionary:
	return {"key": key, "name": name, "path": "", "last_active": NOW, "lit": true, "managers": ms}

func _initialize() -> void:
	OS.set_environment("OFIS_ORNEK", "0")
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.veri_kaynagi = func() -> Dictionary: return cur
	root.add_child(app)
	await _bekle(0.8)
	var mgrs := [M("a", "Aktif", "working", [W("w1", "working"), W("w2", "done")]), M("b", "Bekleyen", "waiting", []), M("c", "Eski1", "away", []), M("d", "Eski2", "away", [])]
	cur = {"now": NOW, "floors": [F("k", "Kat", mgrs)]}
	app.veri_ver(cur)
	await _bekle(0.5)
	# kur() süreleri
	var t0 := Time.get_ticks_usec()
	app._plaza.kur(cur)
	print("plaza.kur süresi ms: ", (Time.get_ticks_usec() - t0) / 1000.0)
	app.kat_ac("k")
	await _bekle(0.7)
	t0 = Time.get_ticks_usec()
	app._ofis.kur(cur["floors"][0])
	print("ofis.kur süresi ms: ", (Time.get_ticks_usec() - t0) / 1000.0)

	# 1) Arşiv açıkken veri imzası değişirse (başka bir işçi bitti) arşiv kapanıyor mu?
	await _tikla(app._ofis._arsiv_r.get_center())
	print("arşiv açık: ", app._ofis.arsiv_acik_mi())
	var d2: Dictionary = cur.duplicate(true)
	d2["floors"][0]["managers"][0]["workers"][0]["state"] = "done"
	cur = d2
	app.veri_ver(d2)
	await _bekle(0.3)
	print("BULGU-ARŞİV: imza değişince arşiv hâlâ açık mı? ", app._ofis.arsiv_acik_mi(), " (false = kullanıcı listesi kendiliğinden kapandı)")

	# 2) Hover kartı bayatlığı
	await _bekle(0.2)
	var kisi: Dictionary = {}
	for e in app._ofis._kisiler:
		if e["wid"] == "w1":
			kisi = e
	if not kisi.is_empty():
		var kp: Vector2 = app._ofis.kamera.unproject_position((kisi["node"] as Node3D).global_position + Vector3(0, 0.5, 0))
		await _hareket(kp)
		var onceki: int = int(app._hover_kisi.get("w", {}).get("tool_count", -1))
		var d3: Dictionary = cur.duplicate(true)
		d3["floors"][0]["managers"][0]["workers"][0]["tool_count"] = 99
		cur = d3
		app.veri_ver(d3)
		await _bekle(0.3)
		print("BULGU-KART: hover kartındaki tool_count (fareyi oynatmadan): ", app._hover_kisi.get("w", {}).get("tool_count", -1), " (gerçek: 99)  önce=", onceki)
	# 3) Kenar tıklamaları (ofis): sahne boşluğu, çubuk boşluğu
	await _tikla(Vector2(8, 100))
	print("sahne boş tıkla -> görünüm: ", app.gorunum)
	# 4) Çubuk düğme kutuları (gerçek px)
	print("BTN_MIN gerçek px: ", app.BTN_MIN.size * 2.0, " BTN_KAPAT: ", app.BTN_KAPAT.size * 2.0, " boşluk gp: ", (app.BTN_KAPAT.position.x - app.BTN_MIN.end.x) * 2.0, " | BTN_GERI: ", app.BTN_GERI.size * 2.0)
	# 5) Küçült
	var m0 := DisplayServer.window_get_mode()
	await _tikla(app.BTN_MIN.get_center())
	print("küçült: mod önce=", m0, " sonra=", DisplayServer.window_get_mode(), " (1=MINIMIZED)")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	await _bekle(0.3)
	# 6) sürükleme bayrağı
	var sz := DisplayServer.window_get_size()
	print("pencere boyutu: ", sz, " konum: ", DisplayServer.window_get_position())
	for basili in [true]:
		var ev := InputEventMouseButton.new()
		ev.position = Vector2(180, 10)
		ev.global_position = Vector2(180, 10)
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		Input.parse_input_event(ev)
	await _bekle(0.1)
	print("sürükleme başladı: ", app._drag)
	var evu := InputEventMouseButton.new()
	evu.position = Vector2(180, 10)
	evu.button_index = MOUSE_BUTTON_LEFT
	evu.pressed = false
	Input.parse_input_event(evu)
	await _bekle(0.1)
	print("bırakınca _drag: ", app._drag)
	# 7) Plazada: lobi/çatı/boş alan tıkla
	app.geri()
	await _bekle(0.6)
	for p in [Vector2(90, 35), Vector2(90, 245), Vector2(10, 150), Vector2(170, 260)]:
		await _tikla(p)
		print("plaza tıkla ", p, " -> ", app.gorunum)
	# 8) Kapat
	print("KAPAT tıklanıyor (süreç çıkmalı)")
	await _tikla(app.BTN_KAPAT.get_center())
	print("KAPAT sonrası hâlâ çalışıyor (beklenmedik)")
	quit()
