extends SceneTree
## Görev çubuğu gizleme sondası (tools/gorev_gizle_test.ps1 çalıştırır; YALNIZ gizli masaüstünde).
## Faz faz mod değiştirir ve "FAZ n ad" satırı yazar; ps1 her fazdan 2 sn sonra pencere stillerini (APPWINDOW/TOOLWINDOW/TOPMOST) örnekler.
## "TIKLA x y" satırı: ps1 ana pencereye gerçek WM_LBUTTON iletisi yollar; "TUS": WM_KEYDOWN Esc. "DURUM ..." satırı: uygulama tepkisi.
## Ortam: OFIS_TEST=1 (test modu: hep üstte test_ust_zorla ile) ya da yok (gerçek mod, sahte APPDATA ile).
var app: Control
var gozlem: Gozlem

## v9a: gerçek iletilerin uygulamaya ulaşıp ulaşmadığını ve uygulama durumunu yazar (sentetik tıklama araştırması).
class Gozlem extends Node:
	var app: Control
	var bas_say := 0
	var birak_say := 0
	var tus_say := 0
	func _input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton or ev is InputEventMouseMotion or ev is InputEventKey:
			var d := ""
			if ev is InputEventMouseButton:
				if ev.pressed:
					bas_say += 1
				else:
					birak_say += 1
			if ev is InputEventKey and ev.pressed:
				tus_say += 1
			if ev is InputEventMouseButton:
				d = "btn%d %s" % [ev.button_index, "bas" if ev.pressed else "birak"]
			print("GIRDI t=%d %s pos=%s gorunum=%s gecis=%s hedef=%s menu=%s" % [Time.get_ticks_msec(), d if d != "" else ev.get_class(), str(ev.position) if "position" in ev else "-", app.gorunum, str(app._gecis), str(app._hedef.get("tip", "")) + ":" + str(app._hedef.get("kimlik", "")), str(app._menu_acik)])

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _faz(n: int, ad: String) -> void:
	print("FAZ %d %s" % [n, ad])

func _durum() -> void:
	print("DURUM mod=%s gorunum=%s boyut=%s ust=%s gozcu_pid=%d" % [app.mod, app.gorunum, str(DisplayServer.window_get_size()), str(DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP)), app.gozcu_pid])

func _initialize() -> void:
	if OS.get_environment("OFIS_MOD") == "":
		OS.set_environment("OFIS_MOD", "bildirim")
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.test_ust_zorla = true
	root.add_child(app)
	gozlem = Gozlem.new()
	gozlem.app = app
	root.add_child(gozlem)
	await _bekle(2.0)
	print("PID ", OS.get_process_id(), " HWND ", DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE), " TEST ", app.test)
	_faz(1, "acilis-" + app.mod)
	_durum()
	await _bekle(5.0)
	app._tepsi._secildi(0)
	await _bekle(1.0)
	_faz(2, "plaza-tepsiden")
	_durum()
	await _bekle(5.0)
	app.hep_ustte_ayarla(false)
	await _bekle(1.0)
	_faz(3, "plaza-hep-ustte-kapali")
	await _bekle(4.0)
	app.hep_ustte_ayarla(true)
	await _bekle(1.0)
	_faz(4, "plaza-hep-ustte-acik")
	await _bekle(4.0)
	app.mod_uygula("serit")
	await _bekle(1.5)
	_faz(5, "serit")
	_durum()
	await _bekle(5.0)
	app.mod_uygula("bildirim")
	await _bekle(1.5)
	_faz(6, "bildirim")
	_durum()
	await _bekle(5.0)
	app.mod_uygula("plaza")
	await _bekle(1.5)
	_faz(7, "plaza-gecis-sonrasi")
	_durum()
	await _bekle(5.0)
	# gerçek girdi: bir kata tıkla -> ofis, Esc -> plaza
	var key := ""
	var fl: Array = app._veri.get("floors", [])
	if fl.size() > 0:
		key = String(fl[0].get("key", ""))
	var pz = app._plaza
	var poly: PackedVector2Array = pz.kat_on(key) if pz != null else PackedVector2Array()
	if poly.size() >= 3:
		var c := Vector2.ZERO
		for q in poly:
			c += q
		c /= float(poly.size())
		_faz(8, "girdi-tikla")
		var b0 := gozlem.birak_say
		var t_tikla := Time.get_ticks_msec()
		print("TIKLA %d %d t=%d" % [int(c.x), int(c.y), t_tikla])
		if OS.get_environment("OFIS_PROBE_ESKI") == "1":
			await _bekle(4.0)   # eski davranış: sabit 4 sn (ps1 yavaşsa tıklama bundan sonra gelir)
		else:
			# v9a: el sıkışma: ps1 tıklamayı gerçekten gönderip uygulama işleyene kadar bekle (en çok 40 sn), sonra geçiş otursun
			while gozlem.birak_say == b0 and Time.get_ticks_msec() - t_tikla < 40000:
				await process_frame
			await _bekle(1.0)
		print("TIKLA_GECIKME_MS %d (iletildi=%s)" % [Time.get_ticks_msec() - t_tikla, str(gozlem.birak_say > b0)])
		_durum()
		var k0 := gozlem.tus_say
		var t_tus := Time.get_ticks_msec()
		print("TUS esc t=%d" % t_tus)
		if OS.get_environment("OFIS_PROBE_ESKI") == "1":
			await _bekle(4.0)
		else:
			while gozlem.tus_say == k0 and Time.get_ticks_msec() - t_tus < 40000:
				await process_frame
			await _bekle(1.0)
		print("TUS_GECIKME_MS %d" % (Time.get_ticks_msec() - t_tus))
		_durum()
	else:
		_faz(8, "girdi-atlandi")
	app.gorev_cubugu_ayarla(true)
	await _bekle(1.0)
	_faz(9, "gorev-cubugunda-goster")
	_durum()
	await _bekle(5.0)
	app.gorev_cubugu_ayarla(false)
	await _bekle(1.5)
	_faz(10, "yine-gizle")
	_durum()
	await _bekle(5.0)
	_faz(11, "son-bekle")
	await _bekle(60.0)
	quit()
