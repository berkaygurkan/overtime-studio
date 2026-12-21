extends SceneTree
## Çalıştır: godot --headless --path . --script res://tests/test_antigravity_adaptor.gd

const A := preload("res://scripts/antigravity_adaptor.gd")
const FIKSTUR := "res://tests/fixtures/antigravity/conversation_metadata.json"
const SIMDI_METIN := "2026-11-27T12:00:00"

var hata := 0
var test_kok := ""
var metadata_yolu := ""
var eski_path := ""
var eski_home := ""
var eski_metadata := ""


func _init() -> void:
	test_kok = ProjectSettings.globalize_path("user://antigravity_adaptor_test")
	metadata_yolu = test_kok + "/conversation_metadata.json"
	eski_path = OS.get_environment("PATH")
	eski_home = OS.get_environment("HOME")
	eski_metadata = OS.get_environment("OFIS_ANTIGRAVITY_METADATA")
	_sil(test_kok)
	DirAccess.make_dir_recursive_absolute(test_kok + "/bin")
	DirAccess.make_dir_recursive_absolute(test_kok + "/home")
	OS.set_environment("PATH", test_kok + "/bin")
	OS.set_environment("HOME", test_kok + "/home")
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", "")
	var f := FileAccess.open(metadata_yolu, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(FIKSTUR))
	f.close()

	_yol_ve_devre_disi_testleri()
	_tarama_testleri()
	_komut_testleri()
	_onbellek_testi()
	_puantaj_testi()
	_wal_ve_hata_koruma_testi()

	_sil(test_kok)
	OS.set_environment("PATH", eski_path)
	OS.set_environment("HOME", eski_home)
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", eski_metadata)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _adaptor(ek: Dictionary = {}) -> AntigravityAdaptor:
	var ayar := {"metadata": metadata_yolu}
	for anahtar in ek:
		ayar[anahtar] = ek[anahtar]
	return A.new(ayar)


func _mudur(liste: Array, id: String) -> Dictionary:
	for oturum in liste:
		if String(oturum["m"]["native_id"]) == id:
			return oturum["m"]
	return {}


func _idler(liste: Array) -> Array:
	var idler: Array = []
	for oturum in liste:
		idler.append(String(oturum["m"]["native_id"]))
	idler.sort()
	return idler


func _kayit(liste: Array, anahtar: String) -> Dictionary:
	for k in liste:
		if String(k["anahtar"]) == anahtar:
			return k["kayit"]
	return {}


func _dosya_yaz(yol: String) -> void:
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_string("")
	f.close()


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)


func _yol_ve_devre_disi_testleri() -> void:
	print("== yollar ve devre dışı")
	var a := A.new()
	esit("sağlayıcı kodu", a.kod, "antigravity")
	esit("varsayılan metadata yolu", a.metadata_yolu, test_kok + "/home/.gemini/antigravity-cli/cache/conversation_metadata.json")
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", metadata_yolu)
	esit("ortam metadata geçersiz kılar", A.new().metadata_yolu, metadata_yolu)
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", "")
	esit("ayar metadata geçersiz kılar", _adaptor().metadata_yolu, metadata_yolu)
	var kapali := _adaptor({"etkin": false})
	esit("devre dışı tarama", kapali.tara(float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))), [])
	esit("devre dışı Puantaj", kapali.puantaj_kayitlari(), [])


func _tarama_testleri() -> void:
	print("== filtreleme, URI ve durum")
	var simdi := float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))
	var a := _adaptor()
	var liste := a.tara(simdi)
	esit("yalnız geçerli ve son 30 gün", _idler(liste), ["active-001", "boundary-004", "idle-002", "no-project-003"])
	var aktif := _mudur(liste, "active-001")
	esit("normalize kimlik", aktif.get("id"), "antigravity:active-001")
	esit("normalize sağlayıcı", aktif.get("provider"), "antigravity")
	esit("başlık", aktif.get("title"), "Multi-provider support")
	esit("yüzde kodlu file URI", aktif.get("_cwd"), "/Users/example/Projects/Overtime Studio")
	esit("son etkinlik UpdatedAt", float(aktif.get("last_active", -1.0)), float(Time.get_unix_time_from_datetime_string("2026-11-27T11:59:30")))
	esit("iki dakika içinde working", aktif.get("state"), "working")
	esit("çalışan Antigravity tur bitişi uydurmaz", aktif.get("tur_bitti"), false)
	esit("üç dakikada idle", _mudur(liste, "idle-002").get("state"), "idle")
	esit("projesiz oturum working", _mudur(liste, "no-project-003").get("state"), "working")
	esit("otuz gün sınırı dahil", _mudur(liste, "boundary-004").get("state"), "idle")
	esit("localhost URI", _mudur(liste, "no-project-003").get("_cwd"), "/Users/example/Projects/No Project")
	esit("durum güveni", aktif.get("durum_guveni"), "tahmini")
	esit("destek seviyesi", aktif.get("destek"), "temel")
	esit("sahte işçi yok", aktif.get("workers"), [])
	var durumlar: Array = []
	for oturum in liste:
		durumlar.append(String(oturum["m"]["state"]))
	esit("waiting üretilmedi", "waiting" in durumlar, false)
	esit("Windows file URI", a._dosya_uri_yolu("file:///C:/Projects/Overtime%20Studio"), "C:/Projects/Overtime Studio")
	esit("uzak URI reddedildi", a._dosya_uri_yolu("file://server/share/project"), "")
	esit("gezinme reddedildi", a._dosya_uri_yolu("file:///Users/example/../secret"), "")


func _komut_testleri() -> void:
	print("== CLI hedefi")
	var simdi := float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))
	var agy := test_kok + "/bin/agy"
	var ozel := test_kok + "/bin/custom-agy"
	_dosya_yaz(agy)
	var a := _adaptor()
	var liste := a.tara(simdi)
	var hedef: Dictionary = _mudur(liste, "active-001")["hedef"]
	esit("PATH agy çözüldü", hedef["komut"], agy)
	esit("CLI açılabilir", hedef["acilabilir"], true)
	esit("proje argümanları", hedef["args"], ["--conversation", "active-001", "--project", "project-alpha"])
	esit("boş proje argümanı atlandı", _mudur(liste, "no-project-003")["hedef"]["args"], ["--conversation", "no-project-003"])
	esit("hedef cwd", hedef["cwd"], "/Users/example/Projects/Overtime Studio")

	_dosya_yaz(ozel)
	var b := _adaptor({"komut": "custom-agy"})
	esit("komut geçersiz kıma", _mudur(b.tara(simdi), "active-001")["hedef"]["komut"], ozel)
	DirAccess.remove_absolute(agy)
	var yedek := test_kok + "/home/.local/bin/agy"
	_dosya_yaz(yedek)
	var c := _adaptor()
	esit("~/.local/bin agy yedeği", _mudur(c.tara(simdi), "active-001")["hedef"]["komut"], yedek)
	DirAccess.remove_absolute(yedek)
	var yok := _adaptor()
	var hedef_yok: Dictionary = _mudur(yok.tara(simdi), "no-project-003")["hedef"]
	esit("eksik komut", hedef_yok["komut"], "")
	esit("eksik komut açılamaz", hedef_yok["acilabilir"], false)
	esit("eksik komut args korunur", hedef_yok["args"], ["--conversation", "no-project-003"])


func _onbellek_testi() -> void:
	print("== metadata mtime önbelleği")
	var simdi := float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))
	var a := _adaptor()
	a.tara(simdi)
	esit("ilk ayrıştırma", a._parse_sayisi, 1)
	var liste := a.tara(simdi + 30.0)
	esit("değişmeyen dosya yeniden ayrıştırılmadı", a._parse_sayisi, 1)
	esit("önbellek durumu yeniden hesaplandı", _mudur(liste, "active-001")["state"], "working")
	liste = a.tara(simdi + 121.0)
	esit("zaman ilerlese de ayrıştırma yok", a._parse_sayisi, 1)
	esit("iki dakika sonrası idle", _mudur(liste, "active-001")["state"], "idle")


func _puantaj_testi() -> void:
	print("== Puantaj kaydı")
	var simdi := float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))
	var a := _adaptor()
	a.tara(simdi)
	var kayitlar := a.puantaj_kayitlari()
	esit("Puantaj kayıt sayısı", kayitlar.size(), 4)
	var r := _kayit(kayitlar, "antigravity:active-001")
	var ts := float(Time.get_unix_time_from_datetime_string("2026-11-27T11:59:30"))
	esit("sentetik anahtar", not r.is_empty(), true)
	esit("müdür kaydı", r["t"], "m")
	esit("tek etkinlik zamanı min", float(r["ts_min"]), ts)
	esit("tek etkinlik zamanı max", float(r["ts_son"]), ts)
	esit("Puantaj başlık", r["baslik"], "Multi-provider support")
	esit("Preview ilk istek", r["ilk_istek"], "Antigravity oturumlarini ofise ekle")
	esit("Puantaj cwd", r["cwd"], "/Users/example/Projects/Overtime Studio")
	esit("kaynak açıkça tahmini", [r["kaynak"], r["tahmini"]], ["antigravity_metadata_updated_at", true])
	esit("süre uydurulmadı", [r["sg_bas"], r["tur"]], [-1.0, []])
	esit("dışlanan oturum kaydı yok", _kayit(kayitlar, "antigravity:internal-006"), {})


func _wal_ve_hata_koruma_testi() -> void:
	print("== WAL DB (-shm olmadan) ve geçici hata koruması")
	var sqlite3 := OturumAdaptor.komut_coz("sqlite3", ["/usr/bin/sqlite3"]) if OS.get_name() == "macOS" else OturumAdaptor.komut_coz("sqlite3", [])
	if sqlite3 == "":
		print("  atlandi: sqlite3 yok")
		return
	var db_yol := test_kok + "/conversation_summaries.db"
	var sql := "PRAGMA journal_mode=WAL; CREATE TABLE conversation_summaries(conversation_id TEXT, title TEXT, preview TEXT, last_modified_time TEXT, workspace_uris TEXT, status TEXT, project_id TEXT, not_fully_idle INTEGER, killed INTEGER); INSERT INTO conversation_summaries VALUES('wal-001', 'WAL Test', 'WAL preview', '2026-11-27T11:59:30Z', '[' || char(34) || 'file:///Users/example/Projects/Overtime' || char(34) || ']', 'CASCADE_RUN_STATUS_RUNNING', '', 1, 0); PRAGMA wal_checkpoint(TRUNCATE);"
	var out: Array = []
	esit("WAL test DB oluştu", OS.execute(sqlite3, PackedStringArray([db_yol, sql]), out), 0)
	for suf in ["-wal", "-shm"]:
		if FileAccess.file_exists(db_yol + suf):
			DirAccess.remove_absolute(db_yol + suf)
	var simdi := float(Time.get_unix_time_from_datetime_string(SIMDI_METIN))
	var a := _adaptor()
	a._app_db_yolu = db_yol
	var liste := a.tara(simdi)
	esit("WAL DB oturumu -shm yokken okundu", _idler(liste), ["active-001", "boundary-004", "idle-002", "no-project-003", "wal-001"])
	esit("WAL DB çalışan durum", _mudur(liste, "wal-001").get("state"), "working")
	esit("kaynak -shm oluşturulmadı", FileAccess.file_exists(db_yol + "-shm"), false)
	# DB geçici olarak bozulsa/kilitlense bile son iyi DB özetleri CLI cache ile ezilmemeli
	DirAccess.remove_absolute(db_yol)
	var corrupted := FileAccess.open(db_yol, FileAccess.WRITE)
	corrupted.store_string("not-a-sqlite-db")
	corrupted.close()
	var liste2 := a.tara(simdi + 2.0)
	esit("geçici DB okuma hatasında önceki DB oturumu korundu", "wal-001" in _idler(liste2), true)
	DirAccess.remove_absolute(db_yol)
