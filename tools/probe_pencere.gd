extends SceneTree
## Pencere bayrağı sondası: farklı Window ayarlarının Windows stilini üretir (tools/pencere_bayraklari.ps1 inceler).
func _initialize() -> void:
	root.gui_embed_subwindows = false
	root.title = "PROBE_ANA"
	var ayar := {
		"A_duz": {},
		"B_popup": {"popup": true},
		"C_transient": {"transient": true},
		"D_popup_transient": {"popup": true, "transient": true},
		"E_poligon": {"poli": true},
	}
	var x := 100
	for ad in ayar:
		var w := Window.new()
		w.title = "PROBE_" + ad
		w.size = Vector2i(320, 72)
		w.borderless = true
		w.transparent = true
		w.transparent_bg = true
		w.always_on_top = true
		w.unfocusable = true
		w.mouse_passthrough = true
		w.exclusive = false
		var a: Dictionary = ayar[ad]
		w.popup_window = a.get("popup", false)
		w.transient = a.get("transient", false)
		if a.get("poli", false):
			w.mouse_passthrough_polygon = PackedVector2Array([Vector2(0, 0), Vector2(2, 0), Vector2(2, 2)])
		root.add_child(w)
		w.position = Vector2i(x, 100)
		x += 340
		w.show()
	await create_timer(7.0).timeout
	quit()
