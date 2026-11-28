extends SceneTree
## v10.5.1: gerçek veride (salt okuma) müdürlerin bildirim alanlarını döker. Argüman: kimlik önekleri (boşsa hepsi, yalnız tur_bitti olanlar).
##   godot --headless --path . --script res://tools/olay_tur_olcum.gd -- e31b6e45 0d5a46ef
func _init() -> void:
	var on: PackedStringArray = OS.get_cmdline_user_args()
	var veri := Okuyucu.new().tara()
	var now := float(veri["now"])
	for f in veri["floors"]:
		for m in f["managers"]:
			var id := String(m["id"])
			var sec := on.is_empty()
			for p in on:
				if id.begins_with(p):
					sec = true
			if not sec:
				continue
			var cal := 0
			for w in m.get("workers", []):
				if String(w.get("state", "")) == "working":
					cal += 1
			print("%s %s durum=%s tur_bitti=%s kaynak=%s wrapup=%s bekleyen_arac=%s/%s arka=%s isci_calisan=%d/%d torun_etkin=%s sessiz_sn=%d metin_soru='%s' -> %s" % [id.substr(0, 8), String(m.get("title", "")).substr(0, 30), m["state"], m["tur_bitti"], m["son_tur_kaynak"], m["son_tur_wrapup"], m["bekleyen_arac"], m["bekleyen_arac_ad"], m.get("arka_plan", false), cal, (m.get("workers", []) as Array).size(), m.get("torun_etkin", false), int(now - float(m["last_active"])), m["son_tur_metin_soru"], Olaylar.bildirim_turu(m, now)])
	quit(0)
