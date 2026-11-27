extends SceneTree
## v10.1: gerçek veride müdür/işçi model dağılımı (YALNIZ OKUR; headless).
## godot --headless --path . --script res://tools/model_tablo.gd

func _init() -> void:
	var o := Okuyucu.new()
	var v := o.tara()
	var say := {}
	for f in v["floors"]:
		for m in f.get("managers", []):
			var mm := String(m.get("model", ""))
			say["mudur:" + mm] = int(say.get("mudur:" + mm, 0)) + 1
			if mm == "fable":
				print("FABLE müdür | %s | %s | %s" % [f["name"], m.get("state", ""), String(m.get("title", "")).left(50)])
			for w in m.get("workers", []):
				var wm := String(w.get("model", ""))
				say["isci:" + wm] = int(say.get("isci:" + wm, 0)) + 1
				if wm == "fable":
					print("FABLE işçi | %s | %s" % [f["name"], String(w.get("desc", "")).left(50)])
	print(say)
	quit()
