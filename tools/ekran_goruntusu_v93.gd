extends SceneTree
## v9.3: bekleyen oturumun "SENİN KARARIN" kutusu (detay) + bildirim kartı alt satırı. Gizli masaüstü: calistir_v3.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v93.gd
var app: Control
var sonuc: Array = []
var _guncel: Dictionary

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/v93_%s.png" % ad))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi_var(t: String) -> bool:
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return true
	return false

func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.5)
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	app.detay_ac("m2")
	await _bekle(1.0)
	await _kaydet("detay_karar")
	_kontrol("detay: SENİN KARARIN başlığı", _yazi_var("SENİN KARARIN"))
	_kontrol("detay: 1. seçenek (Recommended temizlendi)", _yazi_var("Evet, v76'ya geç") and not _yazi_var("Recommended"))
	_kontrol("detay: 2. seçenek", _yazi_var("Önce v75 QA"))
	var kd := Kart.icerik({"tur": "bekliyor", "kat": "Fluff Frenzy", "ad": "Geronimo", "soru": "v76'ya geçeyim mi?", "secenekler": ["Evet, v76'ya geç (Recommended)", "Önce v75 QA"], "zaman": 0.0})
	_kontrol("kart alt satırı: seçenekler", String(kd["alt"]).begins_with("Evet, v76'ya geç / Önce v75 QA"))
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)
