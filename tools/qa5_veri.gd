extends SceneTree
## QA v5: gerçek veri dökümü (headless, salt okur). godot --headless --path . --script res://tools/qa5_veri.gd
const O := preload("res://scripts/okuyucu.gd")
func _init() -> void:
	var o := O.new()
	var simdi := Time.get_unix_time_from_system()
	print("KOK ", o.kok)
	var da := DirAccess.open(o.kok)
	for pdir in da.get_directories():
		var pyol: String = o.kok + "/" + pdir
		var pda := DirAccess.open(pyol)
		for f in pda.get_files():
			if not f.ends_with(".jsonl"): continue
			var fyol := pyol + "/" + f
			var mt := float(FileAccess.get_modified_time(fyol))
			if simdi - mt > O.KAT_PENCERESI: continue
			var oz = O._oturum_ozeti(o._kuyruk_satirlari(fyol, O.KUYRUK_BAYT))
			if not oz.get("mesaj_var", false): continue
			var m: Dictionary = o._mudur_oku(fyol, f.get_basename(), mt, simdi)
			print("OTURUM pdir=%s | id=%s | cwd=%s | proje=%s | durum=%s | yas_dk=%d | baslik=%s | plan=%d/%d | adim=%s" % [pdir, f.substr(0,8), oz["cwd"], o._proje_yolu(oz["cwd"], pdir), m.get("state"), int((simdi - m.get("last_active",0))/60), m.get("title"), m.get("plan_done",0), m.get("plan_total",0), m.get("current_step","")])
	var d := o.tara()
	var Isim = load("res://scripts/isimler.gd")
	Isim.yukle("user://yok.json")
	Isim.isle(d)
	for f in d["floors"]:
		print("KAT key=%s | ad=%s | path=%s" % [f["key"], f["name"], f["path"]])
		for m in f["managers"]:
			print("  M id=%s ad=%s state=%s title=%s | step=%s | plan=%d/%d" % [str(m["id"]).substr(0,8), m["ad"], m["state"], m["title"], m["current_step"], m["plan_done"], m["plan_total"]])
			for w in m["workers"]:
				print("    W %s ad=%s state=%s type=%s desc=%s" % [str(w["id"]).substr(0,8), w["ad"], w["state"], w["type"], w.get("desc","")])
	var keys := {}
	for f in d["floors"]:
		keys[f["key"]] = int(keys.get(f["key"], 0)) + 1
	for k in keys:
		if keys[k] > 1: print("DUPLICATE_KEY ", k, " x", keys[k])
	var file := FileAccess.open("C:/Users/pc/AppData/Local/Temp/ofis_gercek_veri.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(d))
	quit()
