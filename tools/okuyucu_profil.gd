extends SceneTree
## v10.4 ölçüm: okuyucu ilk tara() süresi + aşama dökümü (salt okur; ~/.claude'a yazmaz).
## Çalıştır: $G --headless --path . --script res://tools/okuyucu_profil.gd
## Ortam: PROFIL_SIMDI (sabit "şimdi", unix sn; yoksa şimdiki zaman), PROFIL_JSON (tara() çıktısını sort_keys JSON olarak yaz),
##        PROFIL_KOK (transcript kökü; yoksa ~/.claude/projects), PROFIL_DOKUM=0 (aşama dökümünü atla).
## Döküm, tara()'nın döngüsünü aynı yardımcılarla tekrarlar (HEAD ve v10.4 kodunda ortak adlar) ve okunan baytı dosya boyundan hesaplar.

const O := preload("res://scripts/okuyucu.gd")


func _init() -> void:
	var simdi := float(OS.get_environment("PROFIL_SIMDI")) if OS.get_environment("PROFIL_SIMDI") != "" else Time.get_unix_time_from_system()
	var kok := OS.get_environment("PROFIL_KOK")
	var pu = null
	if OS.get_environment("PROFIL_PUANTAJ_DIZIN") != "":   # eşzamanlı Puantaj ilk taraması (uygulama açılışındaki gibi); kopya dizine yazar
		pu = Puantaj.new(kok, OS.get_environment("PROFIL_PUANTAJ_DIZIN"), "")
		pu.baslat()
	var t0 := Time.get_ticks_usec()
	var o1 = O.new(kok)
	var d: Dictionary = o1.tara(simdi)
	var t1 := Time.get_ticks_usec()
	var o2 = O.new(kok)
	o2.tara(simdi)
	var t2 := Time.get_ticks_usec()
	o1.tara(simdi)
	var t3 := Time.get_ticks_usec()
	var kat := 0
	var mud := 0
	var isc := 0
	for k in d.get("floors", []):
		kat += 1
		for m in k.get("managers", k.get("mudurler", [])):
			mud += 1
			isc += m.get("workers", []).size()
	print("PROFIL ilk_ms=%d ikinci_taze_ms=%d onbellekli_ms=%d kat=%d mudur=%d isci=%d" % [(t1 - t0) / 1000, (t2 - t1) / 1000, (t3 - t2) / 1000, kat, mud, isc])
	if o1.get("prof") is Dictionary and not o1.prof.is_empty():
		print("PROFIL ic: ", JSON.stringify(o1.prof))
	if pu != null:
		var tp := Time.get_ticks_usec()
		pu.kapat()
		print("PROFIL puantaj_kalan_ms=%d" % ((Time.get_ticks_usec() - tp) / 1000))
	var jy := OS.get_environment("PROFIL_JSON")
	if jy != "":
		var f := FileAccess.open(jy, FileAccess.WRITE)
		f.store_string(JSON.stringify(d, " ", true))
		f.close()
	if OS.get_environment("PROFIL_DOKUM") != "0":
		_dokum(kok, simdi, d)
	quit(0)


func _dokum(kok: String, simdi: float, d: Dictionary) -> void:
	var boy_id := {}   # işçi kimliği -> dosya boyu (tur_say okuması: eski = penceredeki hepsi, v10.4 = yalnız gösterilenler)
	var o = O.new(kok)
	var iz := OS.get_environment("PROFIL_IZ") == "1"
	var ac := {"local": 0, "ilk": 0, "mudur": 0, "isci_liste": 0, "tur_say": 0, "isci_kuyruk": 0, "katlar": 0}
	var bayt := {"ilk": 0, "mudur": 0, "tur_say": 0, "isci_kuyruk": 0}
	var t := Time.get_ticks_usec()
	o.local_tara(true)
	ac["local"] += Time.get_ticks_usec() - t
	var en_buyuk := []
	var da := DirAccess.open(o.kok)
	var oturumlar := []
	for pdir in da.get_directories():
		var pyol: String = o.kok + "/" + pdir
		for f in DirAccess.get_files_at(pyol):
			if not f.ends_with(".jsonl"):
				continue
			var fyol := pyol + "/" + f
			var mt := float(FileAccess.get_modified_time(fyol))
			if simdi - mt > O.KAT_PENCERESI and (simdi - mt > O.ALT_PENCERE or not o._alt_klasor_mu(pdir)):
				continue
			var n: int = o._boyut(fyol)
			if iz: printerr("@mudur ", fyol)
			t = Time.get_ticks_usec()
			var ks: PackedStringArray = O._kuyruk_satirlari(fyol, O.KUYRUK_BAYT)
			ac["mudur_kuyruk_oku"] = int(ac.get("mudur_kuyruk_oku", 0)) + Time.get_ticks_usec() - t
			var oz: Dictionary = O._oturum_ozeti(ks)
			bayt["mudur"] += mini(n, O.KUYRUK_BAYT)
			if oz.get("plan_eksik", false) and n > O.KUYRUK_BAYT:
				oz = O._oturum_ozeti(O._kuyruk_satirlari(fyol, O.KUYRUK_BUYUK))
				bayt["mudur"] += mini(n, O.KUYRUK_BUYUK)
			var dt := Time.get_ticks_usec() - t
			ac["mudur"] += dt
			en_buyuk.append([dt / 1000, n / 1048576, f.substr(0, 8)])
			if not oz.get("mesaj_var", false):
				continue
			t = Time.get_ticks_usec()
			if iz: printerr("@ilk ", fyol)
			o._ilk_istek(fyol)
			ac["ilk"] += Time.get_ticks_usec() - t
			bayt["ilk"] += mini(n, O.ILK_BAYT)
			var sdir := fyol.get_basename() + "/subagents"
			t = Time.get_ticks_usec()
			var metalar := []
			if DirAccess.dir_exists_absolute(sdir):
				for g in DirAccess.get_files_at(sdir):
					if g.begins_with("agent-") and g.ends_with(".meta.json"):
						var jy := sdir + "/" + g.trim_suffix(".meta.json") + ".jsonl"
						if FileAccess.file_exists(jy) and simdi - float(FileAccess.get_modified_time(jy)) <= O.ISCI_ARKA_ESKI:
							metalar.append(jy)
			ac["isci_liste"] += Time.get_ticks_usec() - t
			for jy in metalar:
				var nj: int = o._boyut(jy)
				boy_id[jy.get_file().trim_prefix("agent-").trim_suffix(".jsonl")] = nj
				var oo := {"tur_ofset": 0, "tur_ek": 0}
				t = Time.get_ticks_usec()
				if iz: printerr("@tur ", jy)
				if o.has_method("_tur_say_isle"):
					o._tur_say_isle(jy, {}, oo)
				ac["tur_say"] += Time.get_ticks_usec() - t
				bayt["tur_say"] += nj - int(oo.get("tur_ofset_bas", 0))
				t = Time.get_ticks_usec()
				if iz: printerr("@isci ", jy)
				O._isci_bekleyen(O._kuyruk_satirlari(jy, O.KUYRUK_BAYT), {})
				ac["isci_kuyruk"] += Time.get_ticks_usec() - t
				bayt["isci_kuyruk"] += mini(nj, O.KUYRUK_BAYT)
			oturumlar.append(fyol)
	t = Time.get_ticks_usec()
	if iz: printerr("@tara")
	var tam = o.tara(simdi)   # katlari_kur + zincir dahil; okumalar artık önbellekte
	ac["katlar"] = Time.get_ticks_usec() - t
	var gos := 0
	for k0 in d.get("floors", []):
		for m0 in k0.get("managers", []):
			for w0 in m0.get("workers", []):
				gos += int(boy_id.get(String(w0.get("id", "")), 0))
	bayt["tur_say_gosterilen"] = gos
	for k in ac:
		ac[k] = ac[k] / 1000
	for k in bayt:
		bayt[k] = bayt[k] / 1048576
	en_buyuk.sort_custom(func(a, b): return a[0] > b[0])
	print("DOKUM ms=", JSON.stringify(ac), " MB=", JSON.stringify(bayt), " mudur_dosya=", oturumlar.size())
	print("DOKUM en_yavas_mudur [ms, MB, id]: ", JSON.stringify(en_buyuk.slice(0, 6)))
