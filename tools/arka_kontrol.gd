extends SceneTree
## Gerçek veride çalışan/bekleyen müdürler + çalışan işçiler ve nedenleri (headless, salt okur).
func _init() -> void:
	var O = load("res://scripts/okuyucu.gd")
	var d: Dictionary = O.new().tara()
	for fl in d["floors"]:
		for m in fl["managers"]:
			var ws: Array = []
			for w in m.get("workers", []):
				if String(w.get("state", "")) == "working":
					ws.append("%s(%s,bek=%s)" % [String(w.get("type", "")), String(w["id"]).substr(0, 8), String(w.get("bekleyen", ""))])
			if String(m["state"]) in ["working", "delegating", "waiting"] or bool(m.get("arka_plan", false)) or not ws.is_empty():
				print("%-16s %-8s %-10s arka=%s ad=%s isci=%s  %s" % [fl["name"], String(m["id"]).substr(0, 8), m["state"], m.get("arka_plan", false), m.get("bekleyen_arac_ad", ""), ws, String(m["title"]).substr(0, 40)])
	quit()
