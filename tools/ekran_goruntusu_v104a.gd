extends SceneTree
## v10.4 E6 hook köprüsü K1: olay dosyası -> "izin" kartı süresi (<= 3000 ms), tepsi menüsü, Ekle/Kaldır onay diyaloğu. GERÇEK settings.json'a dokunmaz.
## Gizli masaüstü: powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_goruntusu_v104a.gd   (TR)
##                 $env:OFIS_DIL='en'; powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 2 -Betik res://tools/ekran_goruntusu_v104a.gd   (EN)
## Görüntüler: shots/v104a_*.png (EN: v104a_en_*.png). Settings/klasör/yedek geçici (OFIS_HOOK_SETTINGS / _KLASOR / _YEDEK); köprü OFIS_HOOK_ACIK=1 ile açık sayılır.
const ON_EK := "v104a_"
const LIMIT_MS := 3000

var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var en := false
var kok := ""
var gercek := ""

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n := 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s%s.png" % [ON_EK, "en_" if en else "", ad])

func _kaydet_w(w: Window, ad: String) -> void:
	await _kare(4)
	if w == null or not is_instance_valid(w):
		_kontrol("görüntü penceresi var: " + ad, false)
		return
	var img := w.get_texture().get_image()
	img.save_png(_yol(ad))
	print("kaydedildi: ", _yol(ad), " (", img.get_width(), "x", img.get_height(), ")")

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

func _olay_yaz(ad: String, d: Dictionary) -> void:
	var f := FileAccess.open(HookKopru.klasor() + "/" + ad + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()

## Dosyayı bırak -> kart penceresi görünene kadar geçen ms (zaman aşımı 8 sn).
func _kart_suresi(kart_once: int) -> int:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		await process_frame
		if app._bildirim.kart_say > kart_once and app._bildirim.pencere != null:
			return Time.get_ticks_msec() - t0
	return -1

func _initialize() -> void:
	en = OS.get_environment("OFIS_ORNEK") == "en"
	kok = PlatformYol.gecici() + "/ofis_v104a_%d" % Time.get_ticks_msec()
	_sil(kok)
	DirAccess.make_dir_recursive_absolute(kok + "/hook")
	OS.set_environment("OFIS_HOOK_SETTINGS", kok + "/settings.json")
	OS.set_environment("OFIS_HOOK_KLASOR", kok + "/hook")
	OS.set_environment("OFIS_HOOK_YEDEK", kok + "/yedek")
	OS.set_environment("OFIS_HOOK_ACIK", "1")
	OS.set_environment("OFIS_PLAZA_GORUNUM", "kesit")
	gercek = PlatformYol.ev() + "/.claude/settings.json"
	var f := FileAccess.open("res://tests/fixtures/ornek_model_en.json" if en else "res://tests/fixtures/ornek_model.json", FileAccess.READ)
	_guncel = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.6)
	app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
	app.veri_ver(_guncel.duplicate(true))
	await _bekle(1.0)
	await _testler()
	var kotu := sonuc.count(false)
	_sil(kok)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

func _testler() -> void:
	_kontrol("köprü açık sayılır (OFIS_HOOK_ACIK), settings.json yok", app.hook_acik_mi() and not FileAccess.file_exists(kok + "/settings.json"))
	app._bildirim.kal_sn = 3.0
	# müdür + kat adı fikstürden
	var mid := ""
	var kat := ""
	var ad := ""
	for fl in app._veri["floors"]:
		for m in fl["managers"]:
			if mid == "":
				mid = String(m["id"])
				kat = String(fl["name"])
				ad = String(m.get("ad", ""))
	# ---- 1) bilinen müdür: PermissionRequest + Notification (tek kart) -> süre
	var once: int = app.hook_olay_say
	var kart0: int = app._bildirim.kart_say
	_olay_yaz("a1", {"session_id": mid, "hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "npm test", "description": "Run the tests"}, "cwd": "C:/x/ofis"})
	_olay_yaz("a2", {"session_id": mid, "hook_event_name": "Notification", "notification_type": "permission_prompt", "message": "Claude needs your permission to use Bash"})
	var ms: int = await _kart_suresi(kart0)
	print("OLCUM: kart gorunme suresi %d ms (limit %d)" % [ms, LIMIT_MS])
	_kontrol("kart %d ms içinde göründü (0 < ms <= %d)" % [ms, LIMIT_MS], ms > 0 and ms <= LIMIT_MS)
	await _bekle(0.7)
	var e: Dictionary = app.son_hook_olay
	_kontrol("PermissionRequest + Notification -> tek olay (%d)" % (app.hook_olay_say - once), app.hook_olay_say - once == 1)
	_kontrol("olay: tür izin, kat '%s', ad '%s', mid = sid" % [kat, ad], String(e.get("tur", "")) == "izin" and String(e.get("kat", "")) == kat and String(e.get("ad", "")) == ad and String(e.get("mid", "")) == mid)
	_kontrol("metin araç + özet içerir: '%s'" % String(e.get("metin", "")), String(e.get("metin", "")).find("Bash") >= 0 and String(e.get("metin", "")).find("Run the tests") >= 0)
	var kk: Kart = app._bildirim.kart
	_kontrol("kart penceresi izin olayıyla açıldı", kk != null and String(kk.olay.get("tur", "")) == "izin")
	_kontrol("kart tıklanabilirliği = oturum bulunabilirliği (%s)" % str(app.oturum_acilabilir(mid)), kk != null and kk.tiklanabilir == app.oturum_acilabilir(mid))
	await _kaydet_w(app._bildirim.pencere, "kart")
	# ---- 2) bilinmeyen oturum: kat "" ve ad = cwd son klasörü (kart sırada bekler: önceki bitince)
	kart0 = app._bildirim.kart_say
	_olay_yaz("b1", {"session_id": "bilinmeyen-oturum", "hook_event_name": "PermissionRequest", "tool_name": "Edit", "tool_input": {"file_path": "C:/x/proje_x/a.txt"}, "cwd": "C:\\x\\proje_x"})
	var ms2: int = await _kart_suresi(kart0)
	_kontrol("bilinmeyen oturum kartı göründü (%d ms; öncekinin bitmesi dahil)" % ms2, ms2 > 0)
	await _bekle(0.7)
	e = app.son_hook_olay
	_kontrol("bilinmeyen: kat '' ve ad = 'proje_x'", String(e.get("kat", "x")) == "" and String(e.get("ad", "")) == "proje_x")
	await _kaydet_w(app._bildirim.pencere, "kart_bilinmeyen")
	# ---- 3) tepsi menüsü
	app._tepsi.menu_goster(Vector2i(300, 300))
	await _bekle(0.6)
	var mi: int = app._tepsi.menu.get_item_index(91)
	_kontrol("tepsi: 'Hook köprüsü' öğesi var ve işaretli (köprü açık)", mi >= 0 and app._tepsi.menu.is_item_checked(mi) and app._tepsi.menu.get_item_text(mi) == Dil.t("Hook köprüsü: izin istemi kartı"))
	var alt: PopupMenu = app._tepsi._alt_bildir
	var izin_var := false
	for i in alt.item_count:
		if alt.get_item_text(i) == Dil.t("İzin istemi"):
			izin_var = true
	_kontrol("tepsi: Bildirimler alt menüsünde 'İzin istemi' türü", izin_var)
	await _kaydet_w(app._tepsi.menu, "tepsi_menu")
	app._tepsi.menu.hide()
	await _bekle(0.3)
	# ---- 4) Ekle diyaloğu (settings.json yoktu); onayla -> yazıldı; Kaldır diyaloğu; kaldır -> dosya silindi
	app.hook_kopru_tikla()
	await _bekle(0.8)
	_kontrol("Ekle diyaloğu açıldı", app._hook_w != null and is_instance_valid(app._hook_w) and app._hook_w.visible)
	_kontrol("diyalog açıkken _diyalog_acik() true", app._diyalog_acik())
	_kontrol("diyalog açıkken settings.json'a dokunulmadı", not FileAccess.file_exists(kok + "/settings.json"))
	await _kaydet_w(app._hook_w, "onay_ekle")
	_kontrol("Ekle düğmesi metni", app._hook_w.ok_button_text == Dil.t("Ekle") and app._hook_w.cancel_button_text == Dil.t("Vazgeç"))
	app.hook_diyalog_kapat()   # Vazgeç
	await _bekle(0.3)
	_kontrol("Vazgeç: dosya yok", not FileAccess.file_exists(kok + "/settings.json") and not app._diyalog_acik())
	app.hook_kopru_tikla()
	await _bekle(0.5)
	app._hook_w.confirmed.emit()   # Ekle
	await _bekle(0.5)
	var v = JSON.parse_string(FileAccess.get_file_as_string(kok + "/settings.json"))
	_kontrol("Ekle: temp settings.json yazıldı, işaretli girdiler var, acik_mi", v is Dictionary and HookKopru.acik_mi() and v["hooks"].has("PermissionRequest") and v["hooks"].has("Notification"))
	app.hook_kopru_tikla()
	await _bekle(0.8)
	_kontrol("Kaldır diyaloğu açıldı (ok=%s)" % app._hook_w.ok_button_text, app._hook_w != null and app._hook_w.ok_button_text == Dil.t("Kaldır"))
	await _kaydet_w(app._hook_w, "onay_kaldir")
	app._hook_w.confirmed.emit()
	await _bekle(0.5)
	_kontrol("Kaldır: temp settings.json silindi (dosya yoktu), acik_mi false, köprü kapalı", not FileAccess.file_exists(kok + "/settings.json") and not HookKopru.acik_mi() and not app.hook_acik_mi())
	# ---- 5) bozuk settings -> AcceptDialog hata, dosyaya dokunulmaz
	var bf := FileAccess.open(kok + "/settings.json", FileAccess.WRITE)
	bf.store_string("{bozuk")
	bf.close()
	app.hook_kopru_tikla()
	await _bekle(0.6)
	_kontrol("bozuk JSON: hata metni gösterildi, diyalog açılmadı, dosya aynı", app.hook_son_hata != "" and app._hook_w == null and FileAccess.get_file_as_string(kok + "/settings.json") == "{bozuk")
	_kontrol("GERÇEK settings.json hâlâ yok", not FileAccess.file_exists(gercek))
