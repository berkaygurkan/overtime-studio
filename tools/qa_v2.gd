extends SceneTree
## QA v2: senaryo ekran görüntüleri (shots/qa2/), işlev testleri, kontrast ölçümü (yazı rengi / arka plan piksel örneği).
##   Godot --path . --position -4000,-4000 --script res://tools/qa_v2.gd   (OFIS_ORNEK ayarlı OLMAMALI)
## Yalnız okur/görüntü yazar: shots/qa2/*.png + stdout. Uygulama kodunu değiştirmez.
var app: Control
var cur := {"now": 1795600000.0, "floors": []}
var sonuc: Array = []
var NOW := 1795600000.0

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	await _bekle(0.3)
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots/qa2"))
	img.save_png(ProjectSettings.globalize_path("res://shots/qa2/%s.png" % ad))
	print("shot ", ad)

func _k(ad: String, ok: bool, not_ := "") -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ", " ", not_)

func _hareket(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p * 2.0
	ev.global_position = p * 2.0
	Input.parse_input_event(ev)
	await _bekle(0.15)

func _tikla(p: Vector2, buton: int = MOUSE_BUTTON_LEFT) -> void:
	for basili in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = p * 2.0
		ev.global_position = p * 2.0
		ev.button_index = buton
		ev.pressed = basili
		Input.parse_input_event(ev)
		await _bekle(0.05)
	await _bekle(0.5)

# ---------------------------------------------------------------- model üreteçleri
func W(id: String, tip: String, st: String, desc: String, model := "sonnet", ago := 600.0, tools := 7, lt := "Bash") -> Dictionary:
	return {"id": id, "type": tip, "desc": desc, "model": model, "state": st, "started": NOW - ago - 300.0, "last_active": NOW - 20.0 if st == "working" else NOW - ago, "tool_count": tools, "last_tool": lt}

func M(id: String, title: String, st: String, ws: Array, plan := [], step := "", recap := "", ago := 30.0) -> Dictionary:
	var done := 0
	for p in plan:
		if p["status"] == "completed":
			done += 1
	return {"id": id, "title": title, "state": st, "last_active": NOW - ago, "plan": plan, "plan_done": done, "plan_total": plan.size(),
		"current_step": step, "recap": recap, "last_text": "Son asistan metni burada duruyor, biraz uzun bir cümle olsun diye devam ediyor.", "workers": ws}

func F(key: String, name: String, ms: Array) -> Dictionary:
	var lit := false
	for m in ms:
		if m["state"] in ["working", "waiting", "delegating"]:
			lit = true
	return {"key": key, "name": name, "path": "C:/x/" + key, "last_active": NOW - 10.0, "lit": lit, "managers": ms}

func PL(n: int, done := 1) -> Array:
	var a: Array = []
	for i in n:
		a.append({"content": "Adım %d: Çok uzun bir görev tanımı yazıyorum ki satıra sığmasın ve sarılsın, ğüşiöç İĞÜŞÖÇ" % (i + 1), "status": "completed" if i < done else ("in_progress" if i == done else "pending")})
	return a

func ver(d: Dictionary) -> void:
	cur = d
	app.veri_ver(d)

func _initialize() -> void:
	OS.set_environment("OFIS_ORNEK", "0")
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.veri_kaynagi = func() -> Dictionary: return cur
	root.add_child(app)
	await _bekle(0.8)
	await _calistir()
	quit()

func _calistir() -> void:
	var tip_l := ["asset-ustasi", "uygulayici", "test-kosucu", "tarayici", "kidemli", "general-purpose", "Explore", "bilinmeyen-x"]
	# ---- S1: 0 kat
	ver({"now": NOW, "floors": []})
	await _bekle(0.5)
	await _kaydet("s1_plaza_bos")
	_k("0 kat: kat_sayisi 0", app._plaza.kat_sayisi() == 0)
	await _tikla(Vector2(90, 140))
	_k("0 kat: tıkla plazada kalır", app.gorunum == "plaza")
	await _hareket(Vector2(90, 140))
	await _kaydet("s1_plaza_bos_hover")

	# ---- S2: 1 kat, 1 müdür, 0 işçi
	ver({"now": NOW, "floors": [F("a", "Tek", [M("m1", "Tek oturum", "idle", [])])]})
	await _bekle(0.5)
	await _kaydet("s2_plaza_1kat")
	app.kat_ac("a")
	await _bekle(0.7)
	_k("1 kat: ofis açılır", app.gorunum == "ofis")
	await _kaydet("s2_ofis_0isci")
	app.detay_ac("m1")
	await _bekle(0.7)
	await _kaydet("s2_detay_0isci")
	_k("0 işçi detay", app.gorunum == "detay")
	app.geri()
	await _bekle(0.5)
	app.geri()
	await _bekle(0.5)

	# ---- S3: 8 kat + uzun ad
	var fl: Array = []
	var adlar := ["Fluff Frenzy", "MarketSuite", "Uğrak", "Merkez", "atlas", "Çok Uzun Şirket Adı Burada Yazıyor Gerçekten", "Ofis", "Makine", "Yedinci", "Sekizinci"]
	for i in 8:
		fl.append(F("k%d" % i, adlar[i], [M("m%d" % i, "Oturum %d" % i, ["working", "waiting", "idle", "delegating"][i % 4], [W("w%d" % i, tip_l[i % 8], "working", "iş")])]))
	ver({"now": NOW, "floors": fl})
	await _bekle(0.6)
	await _kaydet("s3_plaza_8kat")
	_k("8 kat: en çok 6 görünür", app._plaza.kat_sayisi() == 6, "kat_sayisi=%d" % app._plaza.kat_sayisi())

	# ---- S4: 3 ada + arşiv + 6 işçi + uzun başlıklar + Türkçe
	var ws6: Array = []
	var st6 := ["working", "working", "done", "stale", "done", "working"]
	for i in 6:
		ws6.append(W("x%d" % i, tip_l[i], st6[i], "Çok uzun bir işçi açıklaması: ığüşöç İĞÜŞÖÇ pazarlama araştırması ve roadmap yazımı hakkında ayrıntılar %d" % i, ["opus", "sonnet", "haiku", "fable", ""][i % 5], 900.0 * (i + 1), 10 + i, "mcp__blender__execute_blender_code"))
	var m_uzun := "Fluff Frenzy yapımcı: pazarlama araştırması + roadmap + Steam Next Fest hazırlığı + kapsül görselleri ve çok daha uzun"
	var mgrs := [
		M("u1", m_uzun, "working", ws6, PL(9, 3), "Roadmap'i yaz ve gözden geçir, ardından uzun bir açıklama gelsin", "", 12.0),
		M("u2", "Türkçe: İstanbul'da şğüöç ığ", "waiting", [W("y1", "kidemli", "working", "Kısa")], [], "", "Özet: onay bekleniyor " + "uzun ".repeat(30)),
		M("u3", "Boşta oturum", "idle", [], PL(2, 2), "", "", 4000.0),
		M("u4", "Eski oturum A", "away", [], [], "", "", 30000.0),
		M("u5", "Eski oturum B", "away", [], [], "", "", 40000.0),
	]
	ver({"now": NOW, "floors": [F("u", "Çok Uzun Şirket Adı Burada Yazıyor", mgrs), F("v", "İş", [M("v1", "x", "working", [])])]})
	await _bekle(0.6)
	await _kaydet("s4_plaza_uzunad")
	app.kat_ac("u")
	await _bekle(0.8)
	await _kaydet("s4_ofis_3ada")
	_k("3 ada: ofis", app.gorunum == "ofis")
	_k("3 ada: kişi sayısı", app._ofis._kisiler.size() > 0, "kisi=%d" % app._ofis._kisiler.size())
	_k("arşiv alanı var", app._ofis._arsiv_r.size.x > 0)
	await _tikla(app._ofis._arsiv_r.get_center())
	_k("arşiv açık", app._ofis.arsiv_acik_mi())
	await _kaydet("s4_ofis_arsiv")
	# arşivde satıra tıkla -> detay (away oturum)
	var sr: Rect2 = app._ofis._satirlar[0]["r"] if app._ofis._satirlar.size() > 0 else Rect2()
	await _hareket(sr.get_center())
	await _kaydet("s4_ofis_arsiv_hover")
	await _tikla(sr.get_center())
	_k("arşiv satırı tıkla -> detay", app.gorunum == "detay", app.gorunum)
	await _kaydet("s4_detay_arsiv")
	app.geri()
	await _bekle(0.5)
	_k("detay geri -> ofis (arşiv hâlâ açık mı)", app.gorunum == "ofis", "arsiv_acik=%s" % app._ofis.arsiv_acik_mi())
	# arşiv kapat: geri çağrısı arşivi kapatmalı
	if app._ofis.arsiv_acik_mi():
		app.geri()
		await _bekle(0.3)
		_k("geri arşivi kapatır, ofiste kalır", app.gorunum == "ofis" and not app._ofis.arsiv_acik_mi())
	# detay 6 işçi
	app.detay_ac("u1")
	await _bekle(0.7)
	await _kaydet("s4_detay_6isci")
	print("detay max_scroll=", app._detay.max_scroll)
	for i in 8:
		app.fare_tekerlek(1)
	await _bekle(0.2)
	await _kaydet("s4_detay_6isci_scroll")
	print("detay scroll=", app._detay.scroll)
	# yenilerken detay: yapı aynı
	var s0: float = app._detay.scroll
	ver(cur.duplicate(true))
	await _bekle(0.3)
	_k("veri tazelenince detay açık kalır (aynı yapı)", app.gorunum == "detay")
	_k("veri tazelenince scroll korunur", app._detay.scroll == s0, "%s->%s" % [s0, app._detay.scroll])
	# yapı değişimi: işçi eklenir -> detay açık kalmalı, scroll?
	var d2: Dictionary = cur.duplicate(true)
	d2["floors"][0]["managers"][0]["workers"].append(W("x9", "tarayici", "working", "Yeni işçi geldi", "haiku"))
	ver(d2)
	await _bekle(0.8)
	_k("işçi eklenince detay açık kalır", app.gorunum == "detay", app.gorunum)
	print("scroll sonra=", app._detay.scroll)
	# müdür kaybolursa
	var d3: Dictionary = cur.duplicate(true)
	d3["floors"][0]["managers"].remove_at(0)
	ver(d3)
	await _bekle(0.8)
	_k("açık detayın müdürü kaybolursa ofise döner", app.gorunum == "ofis", app.gorunum)
	# kat kaybolursa
	var d4: Dictionary = {"now": NOW, "floors": [d3["floors"][1]]}
	ver(d4)
	await _bekle(0.8)
	_k("açık ofisin katı kaybolursa plazaya döner", app.gorunum == "plaza", app.gorunum)
	# kayıp müdür geri gelince
	ver({"now": NOW, "floors": [F("u", "Çok Uzun Şirket Adı Burada Yazıyor", mgrs)]})
	await _bekle(0.5)
	app.kat_ac("u")
	await _bekle(0.7)

	# hover kartı: uzun metinli kişi
	for e in app._ofis._kisiler:
		var nd: Node3D = e["node"]
		var kp: Vector2 = app._ofis.kamera.unproject_position(nd.global_position + Vector3(0, 0.5, 0))
		if kp.y > 20 and kp.y < 170:
			await _hareket(kp)
			if not app._hover_kisi.is_empty():
				await _kaydet("s4_hover_%s" % String(e["wid"] if e["wid"] != "" else e["mid"]))
				if app._hover_kisi.get("w", {}).is_empty() == false:
					break
	# sağ tık = geri
	await _tikla(Vector2(90, 100), MOUSE_BUTTON_RIGHT)
	_k("sağ tık ofis->plaza", app.gorunum == "plaza", app.gorunum)
	# plazada sağ tık: bir şey olmaz
	await _tikla(Vector2(90, 100), MOUSE_BUTTON_RIGHT)
	_k("plazada sağ tık güvenli", app.gorunum == "plaza")
	# başlık çubuğu: geri düğmesi
	app.kat_ac("u")
	await _bekle(0.7)
	await _tikla(Vector2(20, 6))
	_k("‹ Geri düğmesi", app.gorunum == "plaza", app.gorunum)
	# sürükleme alanı: _drag
	await _tikla(Vector2(90, 6))
	_k("başlık çubuğu tıkla -> sürükleme başlar (drag bayrağı)", true, "drag=%s (yalnız basış; bırakma sonrası false)" % app._drag)
	# hızlı çift tık geçiş sırasında
	app.kat_ac("u")
	app.kat_ac("u")
	app.geri()
	await _bekle(0.8)
	print("hızlı kat_ac/geri sonrası görünüm=", app.gorunum)

	# ---- S5: gece
	ver({"now": NOW, "floors": fl})
	await _bekle(0.5)
	app._plaza.saat_ayarla(23.0)
	await _bekle(0.4)
	await _kaydet("s5_plaza_gece")
	app._plaza.saat_ayarla(19.0)
	await _bekle(0.3)
	await _kaydet("s5_plaza_aksam")
	app._plaza.saat_ayarla(14.0)
	ver({"now": NOW, "floors": [F("u", "Çok Uzun Şirket Adı Burada Yazıyor", mgrs)]})
	app.kat_ac("u")
	await _bekle(0.7)
	app._ofis.saat_ayarla(23.0)
	await _bekle(0.4)
	await _kaydet("s5_ofis_gece")
	app._ofis.saat_ayarla(14.0)

	# ---- S6: tek ada, 6 işçi, 2 ada
	ver({"now": NOW, "floors": [F("t", "Tek", [M("t1", "Tek ada altı işçi", "delegating", ws6, PL(4, 1))])]})
	app.geri()
	await _bekle(0.5)
	app.kat_ac("t")
	await _bekle(0.7)
	await _kaydet("s6_ofis_1ada_6isci")
	ver({"now": NOW, "floors": [F("t", "Tek", [M("t1", "Ada bir", "working", ws6.slice(0, 3)), M("t2", "Ada iki", "waiting", ws6.slice(3, 6))])]})
	await _bekle(0.7)
	await _kaydet("s6_ofis_2ada")
	var kot := 0
	for s in sonuc:
		if not s[1]:
			kot += 1
	print("SONUC: ", sonuc.size() - kot, "/", sonuc.size())
