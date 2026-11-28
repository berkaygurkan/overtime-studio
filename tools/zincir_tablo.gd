extends SceneTree
## v10.2: üretim zinciri doğrulama tablosu (headless, GERÇEK veri, SALT OKU; çıktı yalnız konsola — kişisel başlık dosyaya yazılmaz).
## Çalıştır: godot --headless --path . --script res://tools/zincir_tablo.gd
## Her müdür: kat | ad kısa | local_id | ust | ham spawnedFrom (dosyanın tamamı JSON.parse ile, okuyucudan bağımsız) | eşleşme | derinlik | rütbe | şerit


func _init() -> void:
	var ok := Okuyucu.new()
	var d: Dictionary = ok.tara()
	var simdi := float(d["now"])
	var ham := _ham_spawned(ok._claude_data_yolu())
	var bagli := 0
	var dogru := 0
	print("kat | ad_kisa | local | ust | spawnedFrom | es | der | rutbe | serit")
	for kat in d["floors"]:
		for m in kat["managers"]:
			var lid := String(m.get("local_id", ""))
			var sf := String(ham.get(lid, ""))
			var es := "-"
			if sf != "":
				bagli += 1
				if String(m.get("ust", "")) == sf:
					dogru += 1
					es = "✓"
				else:
					es = "✗"
			var ad := String(ok._local_bilgi.get(lid, {}).get("ad_kisa", ""))
			print("%s | %s | %s | %s | %s | %s | %d | %s | %s" % [String(kat["name"]).substr(0, 14), ad.substr(0, 18), lid.substr(6, 8), String(m.get("ust", "")).substr(6, 8),
				sf.substr(6, 8), es, int(m.get("derinlik", 0)), String(m.get("rutbe", "")), String(m.get("serit", ""))])
	print("bağlı (spawnedFrom dolu) %d, ust doğru %d (%.1f%%)" % [bagli, dogru, 100.0 * dogru / maxi(bagli, 1)])
	for kat in d["floors"]:
		var ad := String(kat["name"]).to_lower()
		if ad.find("fluff") < 0 and ad.find("pelus") < 0:
			continue
		var fb := 0
		var fd := 0
		for m in kat["managers"]:
			var sf := String(ham.get(String(m.get("local_id", "")), ""))
			if sf != "":
				fb += 1
				if String(m.get("ust", "")) == sf:
					fd += 1
		var oz := Zincir.ozet(kat, simdi)
		print("FF katı: müdür %d, bağlı %d, ust doğru %d | ozet: direktör %d, şerit %d, görünen %d, arşiv %d, çalışan işçi %d" % [
			kat["managers"].size(), fb, fd, oz["direktorler"].size(), oz["seritler"].size(), oz["gorunen"].size(), oz["arsiv"].size(), oz["calisan_isci"]])
	quit(0)


## local_id -> spawnedFrom.sessionId (tam JSON.parse; yalnız bu araçta, yavaş ama bağımsız).
func _ham_spawned(kokd: String) -> Dictionary:
	var out := {}
	if kokd == "" or not DirAccess.dir_exists_absolute(kokd):
		return out
	var cs_liste: Array[String] = [kokd + "/claude-code-sessions"]
	for a in DirAccess.get_directories_at(kokd):
		cs_liste.append(kokd + "/" + a + "/claude-code-sessions")
	for cs in cs_liste:
		if not DirAccess.dir_exists_absolute(cs):
			continue
		for b in DirAccess.get_directories_at(cs):
			for c in DirAccess.get_directories_at(cs + "/" + b):
				var dyol := cs + "/" + b + "/" + c
				for fn in DirAccess.get_files_at(dyol):
					if not (fn.begins_with("local_") and fn.ends_with(".json")):
						continue
					var j = JSON.parse_string(FileAccess.get_file_as_string(dyol + "/" + fn))
					if j is Dictionary and j.get("spawnedFrom") is Dictionary:
						out[String(j.get("sessionId", ""))] = String(j["spawnedFrom"].get("sessionId", ""))
	return out
