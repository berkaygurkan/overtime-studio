extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://scenes/uygulama.tscn")
	var app = packed.instantiate()
	root.add_child.call_deferred(app)
	await process_frame
	await process_frame
	# ilk tarama biraz sürebilir
	for _i in 60:
		await create_timer(0.1).timeout
		if app.has_method("_floor_bul") and not app._veri.get("floors", []).is_empty():
			break
	var floors: Array = app._veri.get("floors", [])
	var ok := true
	print("KAT TESTI başlıyor; kat sayısı=", floors.size())
	for f in floors:
		var key := String(f.get("key", ""))
		var name := String(f.get("name", ""))
		if key == "":
			print("X kat key boş: ", name)
			ok = false
			continue
		app._hedef_calistir({"tip": "kat", "kat_key": key})
		var rehber := 0
		while app._gecis and rehber < 100:
			await process_frame
			rehber += 1
		await create_timer(0.08).timeout
		var kat_ok: bool = app._kat_key == key and app.gorunum == "ofis"
		var floor_ok: bool = not app._floor_bul(key).is_empty()
		print("KAT ", key, " | ", name, " | ", "OK" if kat_ok and floor_ok else "FAIL")
		if not (kat_ok and floor_ok):
			ok = false
	app.queue_free()
	quit(0 if ok else 1)
