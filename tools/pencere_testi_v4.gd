extends SceneTree
## tools/pencere_bayraklari.ps1 ile birlikte: şerit/bildirim penceresi + kart penceresi canlı kalır (Win32 stilleri incelenir).
var _guncel: Dictionary
func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var taban: Dictionary = JSON.parse_string(f.get_as_text())
	_guncel = taban
	var app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await create_timer(1.2).timeout
	app.veri_kaynagi = func() -> Dictionary: return _guncel
	app._bildirim.kal_sn = 20.0
	var d: Dictionary = taban.duplicate(true)
	d["floors"][0]["managers"][0]["state"] = "waiting"
	d["floors"][0]["managers"][0]["last_active"] = 1795599999.0
	_guncel = d
	app.veri_ver(d)
	print("PILL pos=", app._serit.pencere.position, " cx=", app._serit._cx, " y=", app._serit._y, " ofset=", app._serit._ofset, " vis=", app._serit.pencere.visible)
	await create_timer(14.0).timeout
	quit()
