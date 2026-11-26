extends SceneTree
## Okunurluk ölçümü (v3): uygulamanın GERÇEK çizim çağrılarından (Yazi.kayit) her yazı için font px + kontrast (yazı / plaka rengi).
##   OFIS_TEST=1 OFIS_ORNEK=1 Godot --path . --script res://tools/qa_olcum_v3.gd      (calistir_v3.ps1 -Betik res://tools/qa_olcum_v3.gd)
## Eşik: font >= 11 px, kontrast >= 4.5. Eşik altı varsa "GEÇMEZ" yazar.
var app: Control
var tum := {}
var durumlar: Array = []

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _topla(ad: String) -> void:
	Yazi.kayit.clear()
	app._ust.queue_redraw()
	if app._plaza._ovr:
		app._plaza._ovr.queue_redraw()
	if app._ofis._ovr:
		app._ofis._ovr.queue_redraw()
	app._detay.queue_redraw()
	if app._detay._ic:
		app._detay._ic.queue_redraw()
	await _bekle(0.35)
	var n := 0
	for k in Yazi.kayit:
		var key := "%d|%s|%s" % [k["px"], (k["fg"] as Color).to_html(false), (k["bg"] as Color).to_html(false)]
		if not tum.has(key):
			tum[key] = {"m": k["m"], "px": k["px"], "fg": k["fg"], "bg": k["bg"], "nerede": [ad], "adet": 0}
		tum[key]["adet"] += 1
		if ad not in tum[key]["nerede"]:
			tum[key]["nerede"].append(ad)
		n += 1
	print("durum ", ad, ": ", n, " yazı çizimi")

func _hareket(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	Input.parse_input_event(ev)
	await _bekle(0.2)

func _sentetik() -> Dictionary:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var ek: Array = []
	var adlar := ["Çok Uzun Şirket Adı Burada Bitiyor", "atlas", "Merkez", "Kuzey Rüzgârı", "Ş"]
	for i in adlar.size():
		var kopya: Dictionary = (d["floors"][i % 3] as Dictionary).duplicate(true)
		kopya["key"] = "sent-%d" % i
		kopya["name"] = adlar[i]
		for m in kopya["managers"]:
			m["id"] = "%s-%d" % [m["id"], i]
			for w in m["workers"]:
				w["id"] = "%s-%d" % [w["id"], i]
		ek.append(kopya)
	(d["floors"] as Array).append_array(ek)
	return d

func _initialize() -> void:
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	Yazi.kayit_acik = true
	root.add_child(app)
	await _bekle(1.6)
	await _topla("plaza gündüz")
	var pz = app._plaza
	if pz._katlar.size() > 0:
		var kisi: Dictionary = {}
		for k in pz._katlar:
			if (k["kisiler"] as Array).size() > 0:
				kisi = k["kisiler"][0]
				break
		if not kisi.is_empty():
			await _hareket((kisi["rect"] as Rect2).get_center())
			await _topla("plaza hover kişi")
		var fp: PackedVector2Array = pz._katlar[0]["front"]
		await _hareket(fp[0].lerp(fp[1], 0.08).lerp(fp[3].lerp(fp[2], 0.08), 0.6))
		await _topla("plaza hover kat")
	await _hareket(Vector2(2, 2))
	app.saat_degistir(23.0)
	await _bekle(0.4)
	await _topla("plaza gece")
	app.saat_degistir(13.5)
	# 8 katlı sentetik veri: kaydırma göstergeleri, uzun adlar
	app.veri_ver(_sentetik())
	await _bekle(0.5)
	await _topla("plaza 8 kat (kaydırma)")
	pz.kaydir(-1)
	await _bekle(0.4)
	await _topla("plaza kaydırılmış")
	# boş + hata
	app._plaza.hata_metni = "klasör yok: C:/Users/pc/.claude/projects"
	app.veri_ver({"now": 1795600000.0, "floors": [], "error": "klasör yok: C:/Users/pc/.claude/projects"})
	await _bekle(0.4)
	await _topla("plaza 0 kat")
	app.veri_ver(_sentetik())
	await _bekle(0.4)
	app.kat_ac(String(app._veri["floors"][0]["key"]))
	await _bekle(0.8)
	await _topla("ofis")
	var of = app._ofis
	if of._kisiler.size() > 0:
		await _hareket((of._kisiler[0]["rect"] as Rect2).get_center())
		await _topla("ofis hover kişi")
	if of._satirlar.size() > 0:
		await _hareket((of._satirlar[0]["r"] as Rect2).get_center())
		await _topla("ofis hover kart")
	if of._arsiv_r.size.x > 0:
		of.arsiv_degistir()
		await _bekle(0.3)
		await _topla("ofis arşiv")
		of.arsiv_kapat()
	await _hareket(Vector2(2, 2))
	if of._satirlar.size() > 0:
		app.detay_ac(String(of._satirlar[0]["m"]["id"]))
		await _bekle(0.8)
		await _topla("detay")
		app._detay.kaydir(1)
		app._detay.kaydir(1)
		await _bekle(0.3)
		await _topla("detay kaydırılmış")
	app.menu_ac(Vector2(250, 250))
	await _bekle(0.3)
	await _topla("menü")
	app.esc()
	app.lejant_ac()
	await _bekle(0.3)
	await _topla("lejant")
	app.lejant_kapat()
	# tablo
	var liste: Array = tum.values()
	for e in liste:
		e["oran"] = Yazi.oran(e["fg"], e["bg"])
	liste.sort_custom(func(a, b): return a["oran"] < b["oran"])
	var gec := 0
	var kal := 0
	var min_px := 999
	var min_oran := 999.0
	print("")
	print("%-34s %-4s %-7s %-7s %-6s %s" % ["örnek metin", "px", "yazı", "plaka", "oran", "nerede (adet)"])
	for e in liste:
		var ok: bool = e["oran"] >= 4.5 and e["px"] >= 11
		if ok:
			gec += 1
		else:
			kal += 1
		min_px = mini(min_px, e["px"])
		min_oran = minf(min_oran, e["oran"])
		print("%-34s %-4d %-7s %-7s %-6.2f %s %s" % [String(e["m"]).substr(0, 32), e["px"], (e["fg"] as Color).to_html(false), (e["bg"] as Color).to_html(false), e["oran"], ",".join(e["nerede"]).substr(0, 60), "" if ok else "GEÇMEZ"])
	print("ÖZET: %d farklı yazı stili · geçen %d · GEÇMEZ %d · en küçük font %d px · en düşük kontrast %.2f" % [liste.size(), gec, kal, min_px, min_oran])
	var f := Yazi.font()
	print("Nunito 800: 11px büyük harf yüksekliği ≈ %.1f px, 12px ≈ %.1f px (cap=0.705 em)" % [11 * 0.705, 12 * 0.705])
	quit()
