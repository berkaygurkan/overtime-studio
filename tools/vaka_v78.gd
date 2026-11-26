extends SceneTree
## Gerçek vaka (153414a7…): okuyucunun bu oturum için ürettiği alanları yazdırır. godot --headless --path . --script res://tools/vaka_v78.gd
func _init() -> void:
	var ok := Okuyucu.new()
	var d := ok.tara()
	for f in d["floors"]:
		for m in f["managers"]:
			if String(m["id"]).begins_with("153414a7"):
				print("KAT=", f["name"], " durum=", m["state"])
				for k in ["title", "guncel_is", "soru", "recap", "current_step", "surum", "plan_done", "plan_total", "last_tool"]:
					print("  ", k, " = ", m.get(k, "<yok>"))
	quit(0)
