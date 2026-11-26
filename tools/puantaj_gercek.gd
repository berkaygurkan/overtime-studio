extends SceneTree
## Gerçek veriyle Puantaj ölçümü (headless): godot --headless --path . --script res://tools/puantaj_gercek.gd
## ~/.claude/projects SALT OKUNUR. Önbellek user://puantaj_gercek altında (uygulamanın user://puantaj klasörüne dokunmaz).
## Ortam: PUANTAJ_SIFIRLA=1 -> önbelleği silip ilk taramayı yeniden ölçer (varsayılan: 1).

func _sa(sn) -> String:
	return "%.2f sa" % (float(sn) / 3600.0)

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for f in da.get_files():
		da.remove(f)

func _bellek() -> String:
	return "statik %.1f MB (tepe %.1f MB)" % [OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0]

func _yaz(ad: String, a: Dictionary) -> void:
	print("--- ", ad)
	print("  sen_sa=%s ekip_sa=%s overtime=%s yokken=%s gece=%s" % [_sa(a["sen_sn"]), _sa(a["ekip_sn"]), _sa(a["overtime_sn"]), _sa(a["yokken_sn"]), _sa(a["gece_sn"])])
	print("  gorev: isci=%d adim=%d tur=%d (toplam gorev=%d) mesaj=%d  rekor_eszaman=%d  en_yogun_saat=%s" % [a["gorev"]["isci"], a["gorev"]["adim"], a["gorev"]["tur"], a["gorev_toplam"], a["mesaj"], a["rekor_eszaman"], a["en_yogun_saat"]])
	var sd: Array = []
	for s in a["sirket_sira"]:
		sd.append("%s=%s/%d görev" % [s["sirket"], _sa(s["ekip_sn"]), s["gorev"]])
	print("  şirketler: ", ", ".join(sd))
	var cs: Array = []
	for c in (a["calisan_sira"] as Array).slice(0, 5):
		cs.append("%s(%s, %s, %d görev, %d araç)" % [c["ad"], c["tur"], _sa(c["sn"]), c["gorev"], c["arac"]])
	print("  ilk 5 çalışan: ", "; ".join(cs))

func _init() -> void:
	var yol := "user://puantaj_gercek"
	if OS.get_environment("PUANTAJ_SIFIRLA") != "0":
		_sil(yol)
	Isimler.yukle("")
	var p := Puantaj.new("", yol)
	print("kök: ", p.kok, "  tz: +", p.tz_sn / 3600.0, " sa")
	var b0 := _bellek()
	p.baslat()
	var t0 := Time.get_ticks_msec()
	var son_yuzde := -1
	var ana_dongu_gecikme_max := 0
	var onceki := Time.get_ticks_msec()
	while not p.hazir_mi:
		OS.delay_msec(20)
		p.isle()
		var simdi := Time.get_ticks_msec()
		ana_dongu_gecikme_max = maxi(ana_dongu_gecikme_max, simdi - onceki - 20)
		onceki = simdi
		var y := int(p.ilerleme * 10.0)
		if y != son_yuzde:
			son_yuzde = y
			print("  ilerleme %%%d (%.1f sn)" % [y * 10, (simdi - t0) / 1000.0])
	var ilk_ms := Time.get_ticks_msec() - t0
	print("İLK TARAMA: %.1f sn, okunan %.0f MB, %d dosya; ana döngü en uzun bekleme %d ms" % [ilk_ms / 1000.0, p.okunan_bayt / 1048576.0, p.okunan_dosya, ana_dongu_gecikme_max])
	print("bellek önce: ", b0, "  sonra: ", _bellek())
	# artımlı tarama (değişiklik yok): dosya listesi + stat
	var toplam := 0
	for i in 5:
		var t1 := Time.get_ticks_usec()
		p.tara_senkron()
		toplam += Time.get_ticks_usec() - t1
	print("ARTIMLI TARAMA (değişiklik yok, 5 deneme ort.): %.1f ms; okunan bayt %d" % [toplam / 5000.0, p.okunan_bayt])
	var bugun := p.bugun_anahtar()
	print("bugün: ", bugun, " (hafta başı ", p.hafta_baslangici(bugun), ")")
	var bg := p.bugun()
	_yaz("BUGÜN", bg)
	_yaz("BU HAFTA", p.hafta())
	_yaz("BU AY", p.ay())
	var ac := p.ayin_calisani()
	print("ayın çalışanı: ", ac)
	var egri: Array = bg["yogunluk_egri"]
	var s := 0.0
	for k in 14:
		s += float(egri[k])
	print("bugün 00:00-03:30 arası ekip süresi (yoğunluk eğrisinden): %s" % _sa(s * 900.0))
	print("son7: ", p.son7())
	print("kariyer(ilk çalışan): ", p.kariyer(String(bg["calisan_sira"][0]["ad"])) if bg["calisan_sira"].size() > 0 else "-")
	var g1125 := p.gun("2026-11-25")
	print("2026-11-25: ekip=%s sen=%s" % [_sa(g1125["ekip_sn"]), _sa(g1125["sen_sn"])])
	print("kayıtlı gün sayısı: ", p.gunler_listesi().size())
	var csv := "user://puantaj_gercek/puantaj.csv"
	print("csv: ", p.csv_kaydet(csv), " ", FileAccess.get_file_as_string(csv).split("\n").size() - 1, " satır")
	p.kapat()
	print("SONUC: TAMAM")
	quit()
