extends SceneTree
## Gerçek sağlayıcı verilerinde salt okunur smoke testi. İçerik yazdırmaz.
## godot --headless --path . --script res://tools/coklu_smoke.gd

func _init() -> void:
	var c := CokluOkuyucu.new()
	var t0 := Time.get_ticks_msec()
	var d := c.tara()
	var ms := Time.get_ticks_msec() - t0
	var say := {"claude": 0, "codex": 0, "opencode": 0, "antigravity": 0}
	var isci := 0
	var hedefler := {}
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			var p := String(m.get("provider", "claude"))
			say[p] = int(say.get(p, 0)) + 1
			isci += int(m.get("workers", []).size())
			var h: Dictionary = m.get("hedef", {})
			if bool(h.get("acilabilir", false)):
				var st := String(h.get("strateji", "none"))
				hedefler[st] = int(hedefler.get(st, 0)) + 1
	print("ÇOKLU SMOKE: kat=%d oturum=%s işçi=%d hedef=%s süre=%d ms" % [int(d.get("floors", []).size()), JSON.stringify(say), isci, JSON.stringify(hedefler), ms])
	for f in d.get("floors", []):
		print("KAT ", String(f.get("name", "")), " müdür=", int(f.get("managers", []).size()))
	for a in c.adaptorler:
		var raw := a.tara(float(Time.get_unix_time_from_system()))
		print("ADAPTOR ", a.get("kod"), ": normalize kayıt=", raw.size())
	for hata in d.get("hatalar", []):
		print("KAYNAK HATASI: ", hata)
	c.kapat()
	quit(0)
