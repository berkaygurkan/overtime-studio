extends SceneTree
## v9c ölçüm sondası (tools/v9c_olcum.ps1 çalıştırır; YALNIZ gizli masaüstünde). Uygulamayı GERÇEK modda (OFIS_TEST yok, sahte APPDATA) açar,
## OFIS_PROBE_SURE sn bekler. "PID x HWND y" satırı ps1'e el sıkışma işaretidir. Ortam: OFIS_MOD=plaza|serit|bildirim, OFIS_ORNEK=1.
func _initialize() -> void:
	var app: Control = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await create_timer(2.5).timeout
	print("PID ", OS.get_process_id(), " HWND ", DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE),
		" MOD ", app.mod, " HEP_USTTE ", app.hep_ustte, " GOZCU_PID ", app.gozcu_pid, " TEST ", app.test, " SURUM_GECIS ", app._surum_gecis)
	var sure := float(OS.get_environment("OFIS_PROBE_SURE")) if OS.get_environment("OFIS_PROBE_SURE") != "" else 90.0
	await create_timer(sure).timeout
	print("BITTI hep_ustte=", app.hep_ustte)
	quit()
