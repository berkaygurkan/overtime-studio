extends SceneTree
## v10 dil denetimi (headless): $G --headless --path . --script res://tools/dil_denetim.gd [-- dosya1.gd dosya2.gd]
## 1) scripts/*.gd içindeki Dil.t("…") anahtarlarından i18n/en/*.json'da OLMAYANLAR (EKSIK).
## 2) Dil.t( ile sarılmamış, Türkçe harf içeren dize sabitleri (SARILMAMIS) — yorum satırları, print/push_* ve "# dil: yok" işaretli satırlar hariç.
##    Sezgiseldir: Claude verisine ait anahtarlar ya da iç kimlikler bilinçli olarak sarılmayabilir; o satıra "# dil: yok" yaz.
## 3) JSON'da olup kodda kullanılmayan anahtarlar (FAZLA, yalnız bilgi).
## Çıkış: "DIL SONUC: eksik=N sarilmamis=M" ; eksik>0 ise kod 1.

func _initialize() -> void:
	var secili: Array = []
	for a in OS.get_cmdline_user_args():
		secili.append(String(a).get_file())
	Dil.kod = "en"
	Dil.yenile()
	Dil.t("x")   # sözlüğü yükle
	var sozluk: Dictionary = Dil._en
	var rx_t := RegEx.create_from_string("Dil\\.t\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	var rx_dize := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var rx_tr := RegEx.create_from_string("[çğıöşüÇĞİÖŞÜ]")
	var kullanilan := {}
	var eksik := 0
	var sarilmamis := 0
	var d := DirAccess.open("res://scripts")
	for ad in d.get_files():
		if not ad.ends_with(".gd") or (not secili.is_empty() and not ad in secili):
			continue
		var satirlar := FileAccess.get_file_as_string("res://scripts/" + ad).split("\n")
		for i in satirlar.size():
			var s := String(satirlar[i])
			var st := s.strip_edges()
			if st.begins_with("#") or st.begins_with("print") or st.begins_with("push_") or s.find("# dil: yok") >= 0:
				continue
			var kod := s.split(" #", true, 1)[0] if s.find("\"") < 0 or s.find(" #") > s.rfind("\"") else s
			for m in rx_t.search_all(kod):
				var k := m.get_string(1).c_unescape()
				kullanilan[k] = true
				if not sozluk.has(k):
					eksik += 1
					print("EKSIK %s:%d  %s" % [ad, i + 1, k])
			var temiz := rx_t.sub(kod, "", true)
			for m in rx_dize.search_all(temiz):
				var dz := m.get_string(1)
				if rx_tr.search(dz) != null:
					sarilmamis += 1
					print("SARILMAMIS %s:%d  %s" % [ad, i + 1, dz])
	if secili.is_empty():
		for k in sozluk:
			if not kullanilan.has(k):
				print("FAZLA (bilgi)  %s" % k)
	print("DIL SONUC: eksik=%d sarilmamis=%d sozluk=%d" % [eksik, sarilmamis, sozluk.size()])
	quit(1 if eksik > 0 else 0)
