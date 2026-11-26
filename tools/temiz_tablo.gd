extends SceneTree
## v9.6 temiz makine (headless): kişisel katman YOK sayılır, kök ve kullanıcı dosyası ortamdan.
## OFIS_KISISEL=0 OFIS_KOK=<projects> OFIS_TEMIZ_AYAR=<geçici json> $G --headless --path . --script res://tools/temiz_tablo.gd
func _init() -> void:
	AyarKaynak.kullanici_yolu = OS.get_environment("OFIS_TEMIZ_AYAR") if OS.get_environment("OFIS_TEMIZ_AYAR") != "" else "user://temiz_tablo_ayar.json"   # boş yol proje köküne ".json" yazardı
	print("katmanlar: ", AyarKaynak.dosyalar())
	var ok := Okuyucu.new()
	var d: Dictionary = ok.tara()
	for k in d["floors"]:
		var ms: Array = []
		for m in k["managers"]:
			ms.append("%s [%s] bekleme=%s baglam=%s" % [m["title"], m["state"], m.get("bekleme_bas", 0) > 0, m.get("baglam", {}).get("seviye", "-")])
		print("KAT ", k["name"], " | klasor=", k.get("klasor", ""), " | ", ms)
	print("KAT SAYISI ", d["floors"].size(), " hata=", d.get("error", ""))
	quit(0)
