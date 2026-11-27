extends SceneTree
## v9b: gerçek veriyle şirket ataması tablosu (SALT OKUMA, headless; 48 saat penceresi YOK).
## godot --headless --path . --script res://tools/sirket_tablo.gd
## Her ana oturum için: eski kat (v9a ayarlarıyla) -> yeni kat, hangi sinyalin tuttuğu; sonra bugünkü kat görünümü (48 saat + katlama) ve özet.

const ESKI_KAT_ADLARI := {"pelus": "Fluff Frenzy", "market-suite": "MarketSuite", "ugrak": "Uğrak", "oyun": "Makine", "game": "Merkez", "ofis": "Overtime Studio"}
const ESKI_SIRKETLER := {
	"Overtime Studio": ["ofis", "8-bit", "plaza", "overtime"],
	"Fluff Frenzy": ["fluff", "pelus", "patch", "tess", "v7"],
	"MarketSuite": ["marketsuite", "market-suite"],
	"Uğrak": ["uğrak", "ugrak", "randevu"],
}


func _init() -> void:
	var yeni := Okuyucu.new()
	var eski := Okuyucu.new()
	eski.ad_haritasi = ESKI_KAT_ADLARI.duplicate()
	eski.sirketler = ESKI_SIRKETLER.duplicate(true)
	eski.gruplar = {}
	eski.oturum_sirket = {}
	var simdi := Time.get_unix_time_from_system()
	var da := DirAccess.open(yeni.kok)
	var satirlar: Array = []
	var oturumlar: Array = []
	for pdir in da.get_directories():
		var pyol := yeni.kok + "/" + pdir
		var pda := DirAccess.open(pyol)
		for f in pda.get_files():
			if not f.ends_with(".jsonl"):
				continue
			var fyol := pyol + "/" + f
			var mt := float(FileAccess.get_modified_time(fyol))
			var m := yeni._mudur_oku(fyol, f.get_basename(), mt, simdi)
			if m.is_empty():
				continue
			var proje := yeni._proje_yolu(String(m.get("_cwd", "")), pdir)
			var ilk := yeni._ilk_istek(fyol)
			var son := String(m.get("_son_istek", "")) + " " + String(m.get("guncel_is", ""))
			var g := {"id": m["id"], "baslik": m["title"], "son_istek": m.get("_son_istek", ""), "guncel_is": m.get("guncel_is", ""), "ilk_istek": ilk, "proje": proje}
			var yeni_ad := "(gizli)" if yeni.gizli_mi(proje) else yeni.sirket_coz(g)
			var kaynak := "cwd"
			if yeni.oturum_sirket.size() > 0 and yeni_ad != "":
				for onek in yeni.oturum_sirket:
					if String(m["id"]).begins_with(String(onek)):
						kaynak = "elle"
			if kaynak == "cwd":
				if yeni.sirket_bul(String(m["title"]), "") != "":
					kaynak = "başlık"
				elif yeni.sirket_bul("", son) != "":
					kaynak = "son istek/iş"
				elif ilk != "" and yeni.sirket_bul("", ilk) != "":
					kaynak = "ilk istek"
			# eski mantık: başlık, son istek + güncel iş, yoksa klasör son adı
			var eski_ad := eski.sirket_bul(String(m["title"]), son)
			if eski_ad == "":
				var gf := proje.get_file()
				eski_ad = String(ESKI_KAT_ADLARI.get(gf, gf))
			satirlar.append({"id": String(m["id"]).substr(0, 8), "baslik": String(m["title"]).substr(0, 38), "eski": eski_ad, "yeni": yeni_ad,
				"kaynak": kaynak, "son": float(m["last_active"]), "cwd": proje.get_file()})
			oturumlar.append({"m": m.duplicate(true), "proje": proje, "mt": mt, "ilk": ilk})
	satirlar.sort_custom(func(a, b): return String(a["yeni"]) < String(b["yeni"]) or (String(a["yeni"]) == String(b["yeni"]) and float(a["son"]) > float(b["son"])))
	print("=== TABLO: %d ana oturum ===" % satirlar.size())
	print("id       | eski kat           | yeni kat           | sinyal       | cwd         | başlık")
	var sayac := {}
	var degisen := 0
	for s in satirlar:
		var isaret := "" if s["eski"] == s["yeni"] else "  <-- DEĞİŞTİ"
		if s["eski"] != s["yeni"]:
			degisen += 1
		sayac[s["yeni"]] = int(sayac.get(s["yeni"], 0)) + 1
		print("%s | %-18s | %-18s | %-12s | %-11s | %s%s" % [s["id"], s["eski"], s["yeni"], s["kaynak"], String(s["cwd"]).substr(0, 11), s["baslik"], isaret])
	print("--- yeni kat dağılımı (oturum): ", sayac)
	print("--- eskiden farklı: %d / %d" % [degisen, satirlar.size()])
	var imza_s := ""
	var idler: Array = []
	for s in satirlar:
		idler.append("%s=%s" % [s["id"], s["yeni"]])
	idler.sort()
	imza_s = ",".join(idler)
	print("--- ATAMA_IMZASI: %d" % imza_s.hash())
	# bugünkü görünüm: 48 saat + katlama (gerçek saat)
	var katlar := yeni.katlari_kur(oturumlar, simdi)
	print("=== BUGÜNKÜ KATLAR (48 saat penceresi + katlama, katla_gun=%s) ===" % yeni.katla_gun)
	for k in katlar:
		var alt := ""
		for a in k.get("alt_odalar", []):
			alt += " [alt oda %s: %d oturum, son %.1f gün önce]" % [a["ad"], a["oturum_sayisi"], (simdi - float(a["son_etkinlik"])) / 86400.0]
		print("  %-16s grup=%-6s oturum=%d son=%.1f sa önce%s" % [k["name"], k["grup"], (k["managers"] as Array).size(), (simdi - float(k["last_active"])) / 3600.0, alt])
	# katlama senaryosu: Uğrak oturumlarının GERÇEK içeriği 8 gün eski sayılsın (mtime yeni kalır: meta satırları)
	var eskitilmis: Array = []
	for o in oturumlar:
		var c: Dictionary = o.duplicate(true)
		if yeni.sirket_coz({"id": c["m"]["id"], "baslik": c["m"]["title"], "son_istek": c["m"].get("_son_istek", ""), "guncel_is": c["m"].get("guncel_is", ""), "ilk_istek": c.get("ilk", ""), "proje": c["proje"]}) == "Uğrak":
			c["m"]["last_active"] = simdi - 8.0 * 86400.0
		eskitilmis.append(c)
	print("=== SENARYO: Uğrak 8 gündür sessiz -> Başka'nın alt odası ===")
	for k in yeni.katlari_kur(eskitilmis, simdi):
		var alt2 := ""
		for a in k.get("alt_odalar", []):
			alt2 += " [alt_odalar: %s, %d oturum]" % [a["ad"], a["oturum_sayisi"]]
		var tas := 0
		for mm in k["managers"]:
			if mm.has("alt_oda"):
				tas += 1
		print("  %-16s grup=%-6s oturum=%d (taşınan=%d)%s" % [k["name"], k["grup"], (k["managers"] as Array).size(), tas, alt2])
	quit(0)
