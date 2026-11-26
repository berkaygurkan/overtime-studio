extends SceneTree
## Gece ofis görünümünde "z" balonlu kişi sayısı (<=1 olmalı). calistir_v3.ps1 -Ornek 1|0 -Betik res://tools/gece_z_dogrula.gd
func _initialize() -> void:
	OS.set_environment("OFIS_GECE", "1")
	var app: Control = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await create_timer(3.0).timeout
	print("gece=", app.zorla_gece, " floors=", (app._veri.get("floors", []) as Array).size())
	var kotu := 0
	var n := 0
	for f in app._veri.get("floors", []):
		app.kat_ac(String(f["key"]))
		await create_timer(1.2).timeout
		var o = app._ofis
		var z := 0
		var z_ayakta := 0
		var toplam := 0
		for e in o._kisiler:
			toplam += 1
			if String(e["balon"]) == "z":
				z += 1
				if String(e["poz"]) == "ayakta" and String(e["wid"]) != "":
					z_ayakta += 1
		print("KAT ", f["key"], " kisi=", toplam, " z=", z, " z_bosta_ayakta=", z_ayakta, " gece_modu=", o.gece_modu)
		if z_ayakta > 1:
			kotu += 1
		n += 1
		if n == 1:
			root.get_viewport().get_texture().get_image().save_png("res://shots/gece_z_ofis.png")
		app.fare_tikla(Vector2(-50, -50), MOUSE_BUTTON_RIGHT) if false else null
		app.gorunum = app.gorunum
	print("SONUC: ", n, " kat, ", kotu, " kat z>1")
	quit(1 if kotu > 0 else 0)
