extends SceneTree
## Gerçek veride şirket -> proje klasörü -> bulunan ad ve logo kaynağı tablosu (YALNIZ OKUR; headless).
## godot --headless --path . --script res://tools/ad_tablo.gd
## Ortam OFIS_KOK ile transcript kökü verilebilir. Logo önbelleği %TEMP%/overtime_logo_tablo altına yazılır (proje klasörüne yazılmaz).

func _init() -> void:
	Logo.onbellek_dizin = OS.get_environment("TEMP").replace("\\", "/") + "/overtime_logo_tablo"
	var o := Okuyucu.new()
	var adlar_once: Dictionary = {}
	for k in o.ad_haritasi:
		adlar_once[String(k)] = String(o.ad_haritasi[k])
	var v := o.tara()
	print("== ŞİRKET TABLOSU (proje klasörü = oturumların en sık cwd'si)")
	print("%-18s | %-34s | %-16s | %s" % ["şirket", "proje klasörü", "bulunan ad", "karar"])
	# katlardan klasör
	var t0 := Time.get_ticks_msec()
	for f in v["floors"]:
		var ad := String(f["name"])
		var klasor := String(f.get("klasor", ""))
		var bul := ProjeKimlik.ad_oku(klasor)
		var karar := "değişmez"
		if String(bul["ad"]) != "":
			karar = "-> yeniden adlandırılır" if ProjeKimlik.ad_uygun(String(bul["ad"]), ad) else "uygun değil (aynı/içeriyor)"
		print("%-18s | %-34s | %-16s | %s (%s)" % [ad, klasor, bul["ad"], karar, bul["kaynak"]])
	print("dinamik yeniden adlandırma (bu taramada): ", o.dinamik_adlar)
	print("== LOGO TABLOSU")
	print("%-18s | %-6s | %s" % ["şirket", "tür", "kaynak"])
	for f in v["floors"]:
		var ad2 := String(f["name"])
		var r := Logo.sirket_logo(ad2, String(f.get("klasor", "")), Yazi.sirket_renk(ad2))
		print("%-18s | %-6s | %s" % [ad2, r["tur"], r["kaynak"]])
	print("logo süresi ms: ", Time.get_ticks_msec() - t0)
	quit(0)
