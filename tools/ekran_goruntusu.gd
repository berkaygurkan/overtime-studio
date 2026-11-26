extends SceneTree
## Pencereli çalıştır (ekran dışında): Godot --path . --position -4000,-4000 --script res://tools/ekran_goruntusu.gd
## Çıktı: shots/bina.png, shots/kat.png, shots/kat_hover.png

func _kare(n: int) -> void:
	for i in n:
		await process_frame

func _kaydet(ad: String) -> void:
	await _kare(4)
	var img := root.get_viewport().get_texture().get_image()
	var yol := ProjectSettings.globalize_path("res://shots/%s.png" % ad)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	img.save_png(yol)
	print("kaydedildi: ", yol, " ", img.get_size())

func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	m.otomatik_konum = false
	root.add_child(m)
	await _kare(5)
	m._frame = 1
	m.queue_redraw()
	await _kaydet("bina")
	m.kat_ac(0)
	await _kaydet("kat")
	await _kare(2)
	if m._hover_rects.size() > 0:
		m.hover_at(m._hover_rects[0].r.get_center())
	await _kaydet("kat_hover")
	quit()
