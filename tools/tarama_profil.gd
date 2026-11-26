extends SceneTree
## İlk taramanın nereye zaman harcadığını ölçer (headless, salt okur).
## $G --headless --path . --script res://tools/tarama_profil.gd

const O := preload("res://scripts/okuyucu.gd")


func _init() -> void:
	var ok = O.new()
	var simdi := Time.get_unix_time_from_system()
	var t_local0 := Time.get_ticks_usec()
	ok.local_tara()
	var t_local := Time.get_ticks_usec() - t_local0
	var da := DirAccess.open(ok.kok)
	var t_mudur := 0
	var t_isci := 0
	var t_ilk := 0
	var t_liste := 0
	var dosya := 0
	var okunan := 0
	var buyukler: Array = []
	var oturumlar: Array = []
	var t0 := Time.get_ticks_usec()
	for pdir in da.get_directories():
		var pyol: String = ok.kok + "/" + pdir
		var tl := Time.get_ticks_usec()
		var pda := DirAccess.open(pyol)
		var dosyalar := pda.get_files()
		t_liste += Time.get_ticks_usec() - tl
		for f in dosyalar:
			if not f.ends_with(".jsonl"):
				continue
			dosya += 1
			var fyol := pyol + "/" + f
			var mt := float(FileAccess.get_modified_time(fyol))
			if simdi - mt > O.KAT_PENCERESI:
				if simdi - mt > O.ALT_PENCERE or not ok._alt_klasor_mu(pdir):
					continue
			okunan += 1
			var a := Time.get_ticks_usec()
			var isci0: int = 0
			var m: Dictionary = ok._mudur_oku(fyol, f.get_basename(), mt, simdi)
			var b := Time.get_ticks_usec()
			# işçi süresini ayrıca ölç (önbellek dolu olduğundan ikinci çağrı ucuz; ilk çağrıyı ayrı ölçmek için yeni okuyucu)
			var ok2 = O.new()
			var c0 := Time.get_ticks_usec()
			ok2._isciler_oku(fyol.get_basename() + "/subagents", simdi)
			isci0 = Time.get_ticks_usec() - c0
			t_isci += isci0
			t_mudur += (b - a)
			var c := Time.get_ticks_usec()
			var ilk: String = ok._ilk_istek(fyol)
			t_ilk += Time.get_ticks_usec() - c
			buyukler.append([(b - a) / 1000, isci0 / 1000, pdir.substr(maxi(0, pdir.length() - 24)), f.substr(0, 8), FileAccess.open(fyol, FileAccess.READ).get_length() / 1024])
			if not m.is_empty():
				oturumlar.append({"m": m, "proje": ok._proje_yolu(String(m.get("_cwd", "")), pdir), "mt": mt, "ilk": ilk})
	var t_dongu := Time.get_ticks_usec() - t0
	var k0 := Time.get_ticks_usec()
	ok.katlari_kur(oturumlar, simdi)
	var t_kat := Time.get_ticks_usec() - k0
	print("dosya %d, okunan %d, oturum %d" % [dosya, okunan, oturumlar.size()])
	print("local_tara %d ms | liste %d ms | _mudur_oku %d ms (işçi dahil, işçi ayrı ölçüm %d ms) | _ilk_istek %d ms | katlari_kur %d ms | döngü %d ms" % [
		t_local / 1000, t_liste / 1000, t_mudur / 1000, t_isci / 1000, t_ilk / 1000, t_kat / 1000, t_dongu / 1000])
	buyukler.sort_custom(func(x, y): return x[0] > y[0])
	print("en yavaş 15 (müdür ms, işçi ms, klasör, oturum, KB):")
	for i in mini(15, buyukler.size()):
		print("  ", buyukler[i])
	quit(0)
