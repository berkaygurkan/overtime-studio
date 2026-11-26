extends SceneTree
## Gerçek veriyle şeridin her oturum için göstereceği 1./2. satırı ve kaynak alanını listeler (salt okuma, headless).
## godot --headless --path . --script res://tools/serit_tablo.gd
func _init() -> void:
	var ok := Okuyucu.new()
	var d := ok.tara()
	Isimler.yukle("")
	Isimler.isle(d)
	var s := Serit.new()
	s._isleri_cikar(d)
	var bayrak := 0
	var liste: Array = s.isler.duplicate()
	for fl in d["floors"]:
		for mm in fl["managers"]:
			if String(mm["state"]) in ["idle"]:
				liste.append(s._is_kur(fl, mm, 0, float(d["now"])))
	print("TABLO: %d çalışan/bekleyen + %d boşta oturum (boşta olanlar şeritte görünmez; kaynak denetimi için)" % [s.isler.size(), liste.size() - s.isler.size()])
	for it in liste:
		var m := {}
		var kat := {}
		for f in d["floors"]:
			for mm in f["managers"]:
				if String(mm["id"]) == String(it["mid"]):
					m = mm
					kat = f
		var bir := String(it["is"])
		var kaynak := "?"
		var adim := String(m.get("current_step", ""))
		if String(m.get("state", "")) == "waiting" and bir == String(m.get("soru", "")):
			kaynak = "soru (ask)"
		elif adim != "" and (bir == adim or bir.ends_with(" · " + adim)):
			kaynak = "in_progress plan adımı" + (" + sürüm" if bir != adim else "")
		elif bir.begins_with("Son: "):
			kaynak = "son tamamlanan plan adımı"
		elif bir == String(m.get("guncel_is", "")) and String(m.get("recap", "")) != "" and bir == Yazi.ilk_cumle(String(m.get("recap", ""))):
			kaynak = "recap ilk cümle"
		elif bir == String(m.get("title", "")) or bir.ends_with(" · " + String(m.get("title", ""))):
			kaynak = "title (son çare)"
		elif bir == String(m.get("guncel_is", "")):
			kaynak = "guncel_is (diğer)"
		var sorun := []
		for y in ["](", "**", "`", "#local", "mcp__"]:
			if bir.find(y) >= 0:
				sorun.append("markdown:" + y)
		if bir.find("…") >= 0:
			sorun.append("…kesme")
		var iki: Array = (it["satirlar"] as Array).map(func(x): return String(x["m"]))
		for t in iki:
			for y in ["](", "**", "`", "#local", "mcp__"]:
				if String(t).find(y) >= 0:
					sorun.append("satir2 markdown:" + y)
		if not sorun.is_empty():
			bayrak += 1
		print("| %s | %s | %s | %s | %s | %s |" % [String(kat.get("name", "")), String(m.get("title", "")).left(40), bir, " ⟂ ".join(iki), kaynak, "SORUN " + str(sorun) if not sorun.is_empty() else "temiz"])
	print("BAYRAKLI: ", bayrak)
	quit(0)
