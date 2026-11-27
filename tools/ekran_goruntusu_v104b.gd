extends SceneTree
## v10.4 D2 görünüm: "Veri biçimi değişmiş olabilir" plakası (plaza) + tek satır çip (şerit); E7 tanılama kopyalama (OFIS_TEST'te pano yok).
## Gizli masaüstü: powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v104b.gd   (TR)
##                 powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_goruntusu_v104b.gd   (EN, OFIS_DIL=en)
## Veriye saglik.uyari=true enjekte edilir (okuyucu üretimi ayrı). Görüntüler: shots/v104b_*.png
const ON_EK := "v104b_"

var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var _kayit: Array = []
var en := false

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n := 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s%s.png" % [ON_EK, "en_" if en else "", ad])

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi(t: String) -> Dictionary:
	for k in _kayit:
		if String(k.get("m", "")) == t:
			return k
	return {}

func _yazi_kontrol(ad: String, t: String) -> void:
	var k := _yazi(t)
	if k.is_empty():
		_kontrol("%s: '%s' tam çizildi" % [ad, t], false)
		return
	var kn := Yazi.oran(k["fg"], k["bg"])
	print("  ", ad, " px=", k["px"], " kontrast=", snappedf(kn, 0.01))
	_kontrol("%s: '%s' px %d >= 11, kontrast %.2f >= 4,5" % [ad, t, int(k["px"]), kn], int(k["px"]) >= 11 and kn >= 4.5)

func _ver(uyari: bool) -> void:
	var d := _guncel.duplicate(true)
	if uyari:
		d["saglik"] = {"satir": 400, "bozuk": 60, "bilinmeyen": 0, "bilinmeyen_turler": {}, "cc_surum": "2.1.330", "kanarya": false, "uyari": true, "sebep": "bozuk"}
	app.veri_ver(d)

func _topla(cizimler: Array) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	for c in cizimler:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()

func _initialize() -> void:
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")
	en = OS.get_environment("OFIS_ORNEK") == "en" or OS.get_environment("OFIS_DIL") == "en"
	var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json" if en else "res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	_ver(false)
	await _bekle(1.2)
	app.yogunluk_zorla("normal", false)
	await _testler()
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	var pz = app._plaza
	# --- plaza: uyarı yok -> plaka yok
	await _topla([pz._ovr])
	_kontrol("uyarı yok: plaka yok", pz.saglik_plaka_r.size == Vector2.ZERO)
	root.get_viewport().get_texture().get_image().save_png(_yol("plaza_yok"))
	# --- plaza: uyarı var
	var odak0 := DisplayServer.window_is_focused()
	_ver(true)
	await _bekle(0.8)
	pz = app._plaza
	await _topla([pz._ovr])
	_kontrol("uyarı var: plaka çizildi (%s)" % str(pz.saglik_plaka_r), pz.saglik_plaka_r.size.x > 100.0)
	_kontrol("plaka pencere içinde", Rect2(0, 0, 420, 2000).encloses(pz.saglik_plaka_r))
	_yazi_kontrol("başlık", Dil.t("Veri biçimi değişmiş olabilir"))
	_yazi_kontrol("alt satır", Dil.t("Claude Code %s · Tanılama: tepsi menüsü") % "2.1.330")
	_kontrol("odak değişmedi", DisplayServer.window_is_focused() == odak0)
	await _kare(3)
	root.get_viewport().get_texture().get_image().save_png(_yol("plaza_uyari"))
	# --- uyarı kalkınca plaka yok
	_ver(false)
	await _bekle(0.6)
	await _topla([app._plaza._ovr])
	_kontrol("uyarı kalktı: plaka yok", app._plaza.saglik_plaka_r.size == Vector2.ZERO)
	# --- tanılama kopyalama (OFIS_TEST: pano yok, yalnız metin)
	var t: String = app.tanilama_kopyala()
	_kontrol("tanılama metni üretildi (floors: ...)", t.contains("floors: ") and t.contains("app: "))
	_kontrol("tanılama kişisel yol içermiyor", not t.to_lower().replace("\\", "/").contains("c:/"))
	# --- şerit: tek satır çip
	_ver(true)
	app.mod_uygula("serit")
	await _bekle(1.4)
	var s: Serit = app._serit
	s.fare_ustunde(true)
	app.olay_gorsel.sifirla()
	_ver(true)
	await _bekle(0.8)
	await _topla([s])
	_kontrol("şerit çipi çizildi (%s)" % str(s.serit_saglik_r), s.serit_saglik_r.size.x > 100.0)
	_kontrol("şerit çipi pencere içinde", Rect2(0, 0, s.genislik, s.yuk).encloses(s.serit_saglik_r))
	_yazi_kontrol("şerit çipi", Dil.t("Veri biçimi değişmiş olabilir"))
	await _kare(3)
	s.pencere.get_texture().get_image().save_png(_yol("serit_uyari"))
	_ver(false)
	await _bekle(0.6)
	await _topla([s])
	_kontrol("şerit: uyarı kalkınca çip yok", s.serit_saglik_r.size == Vector2.ZERO)
	app.mod_uygula("plaza")
	await _bekle(0.8)
