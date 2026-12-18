extends SceneTree
## v9.2: gerçek puantajdan çalışan unvanları (en çok kullanılan vs imza araç). Headless; sağlayıcılar salt okunur, önbellek user://puantaj_gercek.
func _init() -> void:
	var c := CokluOkuyucu.new()
	var p := Puantaj.new("", "user://puantaj_gercek", "", c)
	p.yukle()
	p.tara_senkron()
	var adlar := {}
	for t in p._gunler:
		for kim in p._gunler[t]["calisan"]:
			adlar[kim] = true
	for ad in adlar:
		var k: Dictionary = p.kariyer(ad)
		print("%-24s en çok=%-12s imza=%-14s unvan=%s" % [ad, k["sevdigi_arac"], k.get("imza_arac", ""), k["unvan"]])
	p.kapat()
	c.kapat()
	quit()
