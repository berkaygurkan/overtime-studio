extends SceneTree
## v9.6 tek seferlik: res://ayarlar.json -> genel (ayarlar.json) + kişisel (ayarlar_kisisel.json). Anahtar sırası korunmaz.
const KISISEL := ["kat_adlari", "sirketler", "gruplar", "oturum_sirket", "yeniden_adlandir", "temalar", "ad_sabit", "proje_klasoru", "logolar"]
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ayarlar.json"))
	var genel := {}
	var kis := {}
	for k in d:
		if k in KISISEL:
			kis[k] = d[k]
		elif k == "isimler":
			var iz: Dictionary = (d[k] as Dictionary).duplicate(true)
			if iz.has("mudur"):
				kis["isimler"] = {"mudur": iz["mudur"]}
				iz.erase("mudur")
			genel[k] = iz
		else:
			genel[k] = d[k]
	var f := FileAccess.open("res://ayarlar_kisisel.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(kis, "  "))
	f.close()
	f = FileAccess.open("res://ayarlar.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(genel, "  "))
	f.close()
	print("genel: ", genel.keys(), "  kisisel: ", kis.keys())
	quit(0)
