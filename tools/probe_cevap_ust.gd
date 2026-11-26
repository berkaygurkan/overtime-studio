extends SceneTree
## v9.6.3: "Claude'a cevap yaz" kutusu plazanın ARKASINDA kalıyordu. Sonda (tools/pencere_bayraklari.ps1 ile, YALNIZ gizli masaüstünde):
## plaza odaklanabilir + hep üstte; cevap kutusu açılır; sonra ana pencere odak kaybındaki gibi NO_FOCUS=true + hep üstte yeniden uygulanır
## (Godot SetWindowPos HWND_TOPMOST -> plaza en üste). ps1 pencereleri z-sırasıyla (üstten alta) yazar: "Claude'a cevap yaz" "Overtime"dan ÖNCE olmalı.
## OFIS_PROBE_ESKI=1 -> eski davranış (odak kaybında koşulsuz bayrak) karşılaştırma için.
var app: Control

func _initialize() -> void:
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.test_ust_zorla = true
	root.add_child(app)
	await create_timer(3.0).timeout
	app.hep_ustte = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, false)   # kullanıcı plazaya tıkladı (odak_al)
	var mid := ""
	for f in app._veri.get("floors", []):
		for m in f.get("managers", []):
			if mid == "" and String(m.get("status", "")) != "waiting":
				mid = String(m.get("id", ""))
				m["local_id"] = "local_probe-0000"
	app.cevap_ac(mid)
	await create_timer(0.5).timeout
	var w: Window = app._cevap_w
	if OS.get_environment("OFIS_PROBE_ESKI") == "1":
		app.odak_birak()   # eski davranış: pencere odak kaybında koşulsuz
		app.ust_koru()
	else:
		app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)   # odak kutuya geçti
	print("PROBE mid=", mid, " kutu=", w != null, " no_focus=", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS))
	await create_timer(30.0).timeout
	quit()
