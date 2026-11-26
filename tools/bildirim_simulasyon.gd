extends SceneTree
## Gerçek transcript'lerle bildirim kuralını sınar (salt okuma, headless):
##   godot --headless --path . --script res://tools/bildirim_simulasyon.gd
## A) yolu "bilardo" içeren projenin en yeni oturumu: şu anki durum.
## B) pelus ana oturumu (b68ec797…): son tur sonlarında ESKİ kural (her tur sonu) ve YENİ kural kaç bildirim üretirdi.
const KOK := "C:/Users/pc/.claude/projects"

func _en_yeni(alt: String) -> String:
	var da := DirAccess.open(KOK)
	var en := ""
	var en_mt := 0
	for d in da.get_directories():
		if d.to_lower().find(alt) < 0:
			continue
		var pda := DirAccess.open(KOK + "/" + d)
		for f in pda.get_files():
			if f.ends_with(".jsonl"):
				var mt := FileAccess.get_modified_time(KOK + "/" + d + "/" + f)
				if mt > en_mt:
					en_mt = mt
					en = KOK + "/" + d + "/" + f
	return en

func _init() -> void:
	var ok := Okuyucu.new()
	var veri := ok.tara()
	Isimler.yukle("")
	Isimler.isle(veri)
	# A) bilardo
	var yol := _en_yeni("bilardo")
	print("A) bilardo en yeni oturum: ", yol)
	var id := yol.get_file().get_basename()
	for f in veri["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == id:
				print("   kat=", f["name"], " ad=", m["ad"], " durum=", m["state"], " tur_bitti=", m["tur_bitti"], " bekleyen_arac=", m["bekleyen_arac"], "/", m["bekleyen_arac_ad"],
					" plan=", m["plan_done"], "/", m["plan_total"], " son_tur_kaynak=", m["son_tur_kaynak"], " wrapup=", m["son_tur_wrapup"])
				print("   guncel_is=", m["guncel_is"], " | soru=", m["soru"], " | last_active önce(sn)=", int(veri["now"] - m["last_active"]))
				print("   bildirim_turu=", Olaylar.bildirim_turu(m))
	# B) pelus ana oturumu
	var yol_b := KOK + "/C--Users-pc-oyun-pelus"
	var dosya := ""
	var pda := DirAccess.open(yol_b)
	for f in pda.get_files():
		if f.begins_with("b68ec797") and f.ends_with(".jsonl"):
			dosya = yol_b + "/" + f
	print("B) pelus ana oturum: ", dosya)
	var satirlar := Okuyucu._kuyruk_satirlari(dosya, 3 * 1024 * 1024)
	var son_idx: Array = []
	for i in satirlar.size():
		var s := satirlar[i]
		if s.begins_with("{\"parentUuid\"") and s.find("\"stop_reason\":\"end_turn\"") >= 0 and s.find("\"type\":\"assistant\"") >= 0 and s.find("\"isSidechain\":true") < 0:
			son_idx.append(i)
	print("   tur sonu (end_turn) sayısı (son 3 MB): ", son_idx.size())
	var eski := 0
	var yeni_bek := 0
	var yeni_bit := 0
	var say := 0
	for k in range(0, son_idx.size()):
		var i: int = son_idx[k]
		var o := Okuyucu._oturum_ozeti(satirlar.slice(0, i + 1))
		var tamam := 0
		for p in o["plan"]:
			if p["status"] == "completed":
				tamam += 1
		var m := {"state": "idle", "tur_bitti": true, "workers": [], "son_tur_wrapup": o["son_tur_wrapup"], "son_tur_soru": o["son_tur_soru"],
			"plan_done": tamam, "plan_total": (o["plan"] as Array).size(), "recap": o["recap"], "bekleyen_arac": o["bekleyen_arac"]}
		var bt := Olaylar.bildirim_turu(m)
		say += 1
		eski += 1   # eski kural: working -> waiting/idle her tur sonunda bildirim
		if bt == "bekliyor":
			yeni_bek += 1
		elif bt == "bitti":
			yeni_bit += 1
		if k >= son_idx.size() - 12 or bt != "" or o["son_tur_kaynak"] == "gorev":
			print("   tur %2d: kaynak=%s wrapup=%s soru=%s plan=%d/%d -> YENİ kural: %s" % [k, o["son_tur_kaynak"], o["son_tur_wrapup"], "var" if String(o["son_tur_soru"]) != "" else "yok", tamam, (o["plan"] as Array).size(), bt if bt != "" else "bildirim yok"])
	print("   ÖZET (3 MB içindeki %d tur sonu, çalışan işçi yok varsayımıyla): eski kural %d bildirim · yeni kural %d (bekliyor %d, bitti %d)" % [say, eski, yeni_bek + yeni_bit, yeni_bek, yeni_bit])
	quit(0)
