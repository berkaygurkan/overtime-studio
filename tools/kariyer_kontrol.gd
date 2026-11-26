extends SceneTree
## v9.4.2: numaralı müdür adı (Geronimo #2) kariyer + müdür ek sayıları (gerçek puantaj, headless; Isimler yüklenmez -> havuz adları görünmez).
func _init() -> void:
	var p := Puantaj.new("", "user://puantaj_gercek")
	p.yukle()
	p.tara_senkron()
	var gl := p.gunler_listesi()
	var a: Dictionary = p.aralik(String(gl[0]), p.bugun_anahtar())
	for ad in ["Geronimo #2", "Max", "Morgan #3"]:
		var k: Dictionary = p.kariyer(ad)
		var cc: Dictionary = a["calisan"].get(String(k.get("kayit_ad", ad)), {})
		print("%-12s bulundu=%s kayit_ad=%s gorev=%d ort_sn=%d verilen_is=%d adim=%d" % [ad, k["bulundu"], k.get("kayit_ad", ""), int(k["gorev"]["toplam"]), int(k["ort_gorev_sn"]), int(cc.get("verilen_is", 0)), int(cc.get("adim", 0))])
	quit()
