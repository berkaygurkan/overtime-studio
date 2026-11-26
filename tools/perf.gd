extends SceneTree
## Performans ölçümü: ofis sahnesi animasyonlu 32 sn çalışır. Dış süreçten CPU/RAM ölçülür (bkz. CLAUDE notu).
##   Godot --path . --position -4000,-4000 --script res://tools/perf.gd

func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var m = JSON.parse_string(f.get_as_text())
	var o = load("res://scenes/ofis.tscn").instantiate()
	root.add_child(o)
	o.kur(m["floors"][0])
	await create_timer(32.0).timeout
	quit()
