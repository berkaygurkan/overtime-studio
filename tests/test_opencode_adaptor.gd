extends SceneTree
## Çalıştır:
## godot --headless --path . --script res://tests/test_opencode_adaptor.gd
## Geçici, sanitize V2 SQLite fikstürü üretir; kaynak dosyalara yazmaz.

const A := preload("res://scripts/opencode_adaptor.gd")
const FIKSTUR := "res://tests/fixtures/opencode"

var hata := 0
var kok := ""
var db_yol := ""
var veri: Dictionary = {}
var simdi := 0.0


func _init() -> void:
	kok = ProjectSettings.globalize_path("user://opencode_adaptor_test")
	_sil(kok)
	DirAccess.make_dir_recursive_absolute(kok)
	db_yol = kok + "/opencode.db"
	veri = _json_nesne(FileAccess.get_file_as_string(FIKSTUR + "/rows.json"))
	simdi = float(veri.get("simdi_ms", 0)) / 1000.0
	_fixture_olustur()
	_ana_testler()
	_onbellek_testleri()
	_yol_ve_komut_testleri()
	_arsiv_filtre_testi()
	_eski_sema_testleri()
	_sil(kok)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func dogru(ad: String, v) -> void:
	esit(ad, bool(v), true)


func _json_nesne(s: String) -> Dictionary:
	var v = JSON.parse_string(s)
	return v if v is Dictionary else {}


func _sql_deger(v) -> String:
	if v == null:
		return "NULL"
	if v is bool:
		return "1" if v else "0"
	if v is int or v is float:
		return str(v)
	return "'" + String(v).replace("'", "''") + "'"


func _boru_oku(dosya: FileAccess) -> String:
	var bayt := PackedByteArray()
	while true:
		var parca := dosya.get_buffer(65536)
		if parca.is_empty():
			break
		bayt += parca
	return bayt.get_string_from_utf8()


func _sqlite_calistir(yol: String, sql: String, _ek_arg: Array = []) -> int:
	# Godot'un bu derlemesinde doğrudan uzun/quote içeren argv bazı durumlarda
	# bozuluyor; SQL'i geçici dosyadan veriyoruz. Veritabanı hâlâ CLI tarafından
	# normal oluşturma/güncelleme kipiyle açılır (adaptör salt okunur kullanır).
	var sql_yol := kok + "/query.sql"
	var sf := FileAccess.open(sql_yol, FileAccess.WRITE)
	sf.store_string(sql)
	sf.close()
	var pipe = OS.execute_with_pipe("/bin/sh", ["-c", "/usr/bin/sqlite3 -bail \"$1\" < \"$2\"", "opencode-test", yol, sql_yol], true)
	if not (pipe is Dictionary) or not pipe.has("stdio"):
		return 2
	if pipe["stdio"] is FileAccess:
		var cf: FileAccess = pipe["stdio"]
		_boru_oku(cf)
		cf.close()
	if pipe.get("stderr") is FileAccess:
		var ef: FileAccess = pipe["stderr"]
		var hata_metni := _boru_oku(ef).strip_edges()
		ef.close()
		if hata_metni != "":
			print("  sqlite: ", hata_metni)
	var pid := int(pipe.get("pid", 0))
	while pid > 0 and OS.is_process_running(pid):
		OS.delay_msec(5)
	return OS.get_process_exit_code(pid) if pid > 0 else 2


func _fixture_olustur() -> void:
	var sql := FileAccess.get_file_as_string(FIKSTUR + "/schema.sql") + "\nBEGIN;\n"
	for s in veri.get("sessions", []):
		var d: Dictionary = s
		sql += "INSERT INTO session_v2 (id,parent_id,directory,title,agent,model,time_created,time_updated,time_idle,idle_outcome,time_busy,tokens_input,tokens_output,tokens_reasoning,tokens_cache_read,tokens_cache_write) VALUES ("
		var values: Array = [d.get("id"), d.get("parent_id"), d.get("directory"), d.get("title"), d.get("agent"), d.get("model"), d.get("time_created"), d.get("time_updated"), d.get("time_idle"), d.get("idle_outcome"), d.get("time_busy"), d.get("tokens_input"), d.get("tokens_output"), d.get("tokens_reasoning"), d.get("tokens_cache_read"), d.get("tokens_cache_write")]
		for i in values.size():
			if i > 0:
				sql += ","
			sql += _sql_deger(values[i])
		sql += ");\n"
	for m in veri.get("messages", []):
		var d: Dictionary = m
		sql += "INSERT INTO session_message (id,session_id,type,seq,time_created,time_updated,data) VALUES (%s,%s,%s,%d,%d,%d,%s);\n" % [
			_sql_deger(d.get("id")), _sql_deger(d.get("session_id")), _sql_deger(d.get("type")),
			int(d.get("seq", 0)), int(d.get("time_created", 0)), int(d.get("time_updated", 0)),
			_sql_deger(JSON.stringify(d.get("data", {})))
		]
	for p in veri.get("parts", []):
		var d: Dictionary = p
		sql += "INSERT INTO session_part (message_id,session_id,ordinal,type,call_id,time_created,time_updated,data) VALUES (%s,%s,%d,%s,%s,%d,%d,%s);\n" % [
			_sql_deger(d.get("message_id")), _sql_deger(d.get("session_id")), int(d.get("ordinal", 0)),
			_sql_deger(d.get("type")), _sql_deger(d.get("call_id")), int(d.get("time_created", 0)),
			int(d.get("time_updated", 0)), _sql_deger(JSON.stringify(d.get("data", {})))
		]
	sql += "COMMIT;\n"
	esit("geçici V2 fikstürü oluşturuldu", _sqlite_calistir(db_yol, sql), 0)
	esit("fikstür satırları sanitize", veri.get("sessions", []).size(), 8)


func _mudurlar(liste: Array) -> Dictionary:
	var out: Dictionary = {}
	for o in liste:
		var m: Dictionary = o["m"]
		out[String(m.get("native_id", ""))] = m
	return out


func _kayit(a, id: String) -> Dictionary:
	for k in a.puantaj_kayitlari():
		if String(k.get("anahtar", "")) == "opencode:" + id:
			return k.get("kayit", {})
	return {}


func _arac_toplam(r: Dictionary) -> int:
	var n := 0
	for c in r.get("sayac", {}).values():
		n += int(c.get("arac", 0))
	return n


func _ana_testler() -> void:
	print("== salt okunur + normalize")
	var once_bayt := FileAccess.get_file_as_bytes(db_yol)
	var once_mt := FileAccess.get_modified_time(db_yol)
	esit("kaynak dosya salt okunur işaretlendi", OS.execute("chmod", ["444", db_yol]), 0)
	var fake := kok + "/opencode-cli-test"
	var f := FileAccess.open(fake, FileAccess.WRITE)
	f.store_string("#!/bin/sh\nexit 0\n")
	f.close()
	esit("sahte CLI hazır", OS.execute("chmod", ["755", fake]), 0)
	var a = A.new({"db": db_yol, "komut": fake})
	var liste := a.tara(simdi)
	esit("tarama hatası yok", a.hata, "")
	dogru("OturumAdaptor sözleşmesi", a is OturumAdaptor)
	esit("sağlayıcı kodu", a.kod, "opencode")
	for model_id in ["hy4", "glm", "gemini", "hungerg", "nemotron", "tidepool"]:
		esit("düz model ID: " + model_id, a._model_adi(model_id, ""), model_id)
	esit("JSON model object", a._model_adi("{\"id\":\"worker-model\",\"providerID\":\"test\"}", ""), "worker-model")
	esit("JSON model array", a._model_adi("[\"array-model\",\"fallback\"]", ""), "array-model")
	dogru("salt okunur kipi", a.salt_okunur)
	esit("veritabanı baytları değişmedi", FileAccess.get_file_as_bytes(db_yol), once_bayt)
	esit("veritabanı mtime değişmedi", FileAccess.get_modified_time(db_yol), once_mt)
	dogru("SQLite yan dosya oluşmadı", not FileAccess.file_exists(db_yol + "-wal") and not FileAccess.file_exists(db_yol + "-shm"))

	var ms := _mudurlar(liste)
	esit("altı güncel kök yönetici", ms.size(), 6)
	dogru("31 günlük oturum elendi", not ms.has("ses_old"))
	esit("başlık", ms["ses_root"]["title"], "OpenCode ana iş")
	esit("ana oturum aktif işçiyle delegating", ms["ses_root"]["state"], "delegating")
	esit("durum güveni kesin", ms["ses_root"]["durum_guveni"], "kesin")
	esit("tek doğrudan işçi", ms["ses_root"]["workers"].size(), 1)
	var w: Dictionary = ms["ses_root"]["workers"][0]
	esit("işçi global kimliği", w["id"], "opencode:ses_worker")
	esit("işçi native kimliği", w["native_id"], "ses_worker")
	esit("işçi sağlayıcısı", w["provider"], "opencode")
	esit("işçi tipi", w["type"], "test")
	esit("işçi modeli", w["model"], "worker-model")
	esit("işçi çalışıyor", w["state"], "working")
	esit("işçi durum güveni", w["durum_guveni"], "kesin")
	esit("bağımsız aktif oturum working", ms["ses_active"]["state"], "working")
	esit("succeeded idle", ms["ses_idle"]["state"], "idle")
	esit("failed idle", ms["ses_failed"]["state"], "idle")
	esit("failed tur bitiş bildirimi yok", ms["ses_failed"]["tur_bitti"], false)
	esit("failed tur kaynağı bilinmiyor", ms["ses_failed"]["son_tur_kaynak"], "bilinmiyor")
	esit("interrupted idle", ms["ses_interrupted"]["state"], "idle")
	dogru("metin onay sorusu kanıt sayılmaz", not bool(ms["ses_failed"]["approval_evidence"]))
	esit("açık question kanıtı waiting", ms["ses_approval"]["state"], "waiting")
	dogru("açık question kanıtı bulundu", bool(ms["ses_approval"]["approval_evidence"]))
	esit("son asistan metni", ms["ses_root"]["last_text"], "Son asistan yanıtı")
	esit("son kullanıcı metni", ms["ses_root"]["_son_istek"], "Son kullanıcı isteği")
	esit("ilk kullanıcı metni", ms["ses_root"]["ilk_istek"], "İlk kullanıcı isteği")
	esit("son araç", ms["ses_root"]["last_tool"], "bash")
	esit("son araç durumu", ms["ses_root"]["last_tool_state"], "running")
	esit("araç sayısı gömülü kopyalar sayılmaz", ms["ses_root"]["tool_count"], 2)
	esit("bağlam tokenleri", ms["ses_root"]["context_tokens"], 3100)

	var hedef: Dictionary = ms["ses_root"]["hedef"]
	dogru("hedef açılabilir", hedef["acilabilir"])
	esit("hedef komut override", hedef["komut"], fake)
	esit("hedef args", hedef["args"], ["--session", "ses_root", "/tmp/OpenCodeFixture/ana"])
	esit("hedef native id", hedef["native_id"], "ses_root")
	esit("hedef cwd", hedef["cwd"], "/tmp/OpenCodeFixture/ana")
	esit("hedef strateji", hedef["strateji"], "opencode_cli")

	var kayitlar := a.puantaj_kayitlari()
	esit("sentetik Puantaj kayıt sayısı", kayitlar.size(), 7)
	var kr := _kayit(a, "ses_root")
	var kw := _kayit(a, "ses_worker")
	esit("müdür Puantaj tipi", kr["t"], "m")
	esit("işçi Puantaj tipi", kw["t"], "i")
	esit("işçi Puantaj ana anahtarı", kw["ana"], "opencode:ses_root")
	esit("müdür araç sayacı", _arac_toplam(kr), 2)
	esit("işçi araç sayacı", _arac_toplam(kw), 1)
	esit("Puantaj ilk istek", kr["ilk_istek"], "İlk kullanıcı isteği")
	esit("Puantaj son istek", kr["son_istek"], "Son kullanıcı isteği")
	esit("Puantaj güncel metin", kr["guncel"], "Son asistan yanıtı")
	esit("Puantaj insan mesaj sayısı", kr["mesaj"].size(), 2)
	esit("Puantaj kapanan tur", kr["tur"].size(), 1)
	esit("aktif işçi bitmemiş", kw["bitti"], false)
	var takilmis := _mudurlar(a.tara(simdi + 1900.0))
	esit("eski busy işareti yöneticiyi idle yapar", takilmis["ses_active"]["state"], "idle")
	esit("eski busy işareti işçiyi stale yapar", takilmis["ses_root"]["workers"][0]["state"], "stale")
	a.kapat()


func _onbellek_testleri() -> void:
	print("== artımlı önbellek")
	esit("güncelleme için yazılabilir", OS.execute("chmod", ["644", db_yol]), 0)
	var a = A.new({"db": db_yol, "komut": ""})
	a.tara(simdi)
	a.tara(simdi + 1.0)
	a.tara(simdi + 2.0)
	esit("tekrar taramada araç sayısı sabit", _arac_toplam(_kayit(a, "ses_root")), 2)
	esit("tekrar taramada işçi sayısı sabit", _arac_toplam(_kayit(a, "ses_worker")), 1)

	# session_v2.time_updated değişmez; yalnız parçanın zamanı ve durumu değişir.
	var yeni_nesne: Dictionary = veri["parts"][5]["data"].duplicate(true)
	yeni_nesne["state"]["status"] = "error"
	var yeni_data := JSON.stringify(yeni_nesne)
	var sql := "UPDATE session_part SET time_updated = time_updated + 100, data = '%s' WHERE message_id = 'msg_worker_a1' AND ordinal = 1;" % yeni_data.replace("'", "''")
	esit("parça zamanı güncellendi", _sqlite_calistir(db_yol, sql, ["-bail"]), 0)
	a.tara(simdi + 3.0)
	var ms := _mudurlar(a.tara(simdi + 4.0))
	esit("parça zamanı önbelleği tazeler", ms["ses_root"]["workers"][0]["last_tool_state"], "error")
	esit("güncellenmiş parça bir kez sayılır", _arac_toplam(_kayit(a, "ses_worker")), 1)

	# Yeni parça kimliği de tek başına değişiklik sinyali olmalı.
	var yeni_parca := {
		"message_id": "msg_worker_a1", "session_id": "ses_worker", "ordinal": 2,
		"type": "tool", "call_id": "call_glob", "time_created": 1999996390000, "time_updated": 1999996390000,
		"data": {"type": "tool", "id": "call_glob", "name": "glob", "state": {"status": "completed", "input": {}, "content": [{"type": "text", "text": "sanitized.txt"}]}, "time": {"created": 1999996390000, "completed": 1999996390000}}
	}
	var insert_sql := "INSERT INTO session_part (message_id,session_id,ordinal,type,call_id,time_created,time_updated,data) VALUES ('msg_worker_a1','ses_worker',2,'tool','call_glob',1999996390000,1999996390000,'%s');" % JSON.stringify(yeni_parca["data"]).replace("'", "''")
	esit("yeni parça eklendi", _sqlite_calistir(db_yol, insert_sql, ["-bail"]), 0)
	a.tara(simdi + 5.0)
	esit("yeni parçadan sonra araç sayısı 2", _arac_toplam(_kayit(a, "ses_worker")), 2)
	a.tara(simdi + 6.0)
	esit("yeni parça tekrar sayılmaz", _arac_toplam(_kayit(a, "ses_worker")), 2)
	a.kapat()


func _yol_ve_komut_testleri() -> void:
	print("== yol + komut override")
	var ro = A.new({"db": db_yol, "komut": ""})
	dogru("salt okunur bağlantı açıldı", ro._baglan())
	esit("yazma sorgusu reddedildi", ro._sorgu("UPDATE session_v2 SET title = 'yazilamaz' WHERE id = 'ses_root'"), null)
	dogru("bağlantı salt okunur", ro.salt_okunur)
	ro.kapat()
	var kontrol := _mudurlar(A.new({"db": db_yol, "komut": ""}).tara(simdi))
	esit("reddedilen yazma veriyi değiştirmedi", kontrol["ses_root"]["title"], "OpenCode ana iş")

	var eski_env := OS.get_environment("OFIS_OPENCODE_DB")
	OS.set_environment("OFIS_OPENCODE_DB", db_yol)
	var a = A.new({})
	esit("varsayılan PlatformYol.opencode_db", a.db_yol, PlatformYol.opencode_db())
	esit("ortam DB override'ı taranır", a.tara(simdi).size(), 6)
	if eski_env == "":
		OS.unset_environment("OFIS_OPENCODE_DB")
	else:
		OS.set_environment("OFIS_OPENCODE_DB", eski_env)
	a.kapat()

	var eksik = A.new({"db": db_yol, "komut": kok + "/yok-opencode"})
	var ms := _mudurlar(eksik.tara(simdi))
	var hedef: Dictionary = ms["ses_root"]["hedef"]
	dogru("eksik override komut açılamaz", not hedef["acilabilir"])
	esit("eksik override komut boş", hedef["komut"], "")
	esit("eksik override yine de session args", hedef["args"], ["--session", "ses_root", "/tmp/OpenCodeFixture/ana"])
	eksik.kapat()


func _eski_sema_testleri() -> void:
	print("== eski düzenler graceful")
	var jsonl := kok + "/eski.jsonl"
	var f := FileAccess.open(jsonl, FileAccess.WRITE)
	f.store_string("{\"type\":\"user\",\"text\":\"sanitized\"}\n")
	f.close()
	var a = A.new({"db": jsonl})
	esit("JSONL boş sonuç", a.tara(simdi), [])
	dogru("JSONL açık hata", a.hata.contains("JSONL"))
	esit("JSONL Puantaj kaydı uydurulmadı", a.puantaj_kayitlari(), [])
	a.kapat()

	var v1 := kok + "/v1.db"
	esit("V1 fikstürü oluşturuldu", _sqlite_calistir(v1, "CREATE TABLE session (id TEXT PRIMARY KEY);", ["-bail"]), 0)
	var b = A.new({"db": v1})
	esit("V1 boş sonuç", b.tara(simdi), [])
	dogru("V1 açık hata", b.hata.contains("V1") or b.hata.contains("V2"))
	b.kapat()


func _arsiv_filtre_testi() -> void:
	print("== time_archived filtresi")
	var sql_ek := "ALTER TABLE session_v2 ADD COLUMN time_archived INTEGER;\nUPDATE session_v2 SET time_archived = 1795000000000 WHERE id = 'ses_root';\n"
	esit("time_archived sütunu eklendi", _sqlite_calistir(db_yol, sql_ek), 0)
	var a = A.new({"db": db_yol})
	var ms := _mudurlar(a.tara(simdi))
	dogru("arşivlenen ses_root masada yok", not ms.has("ses_root"))
	dogru("arşivlenen ses_root Puantajda yok", _kayit(a, "ses_root").is_empty())
	# İkinci turda time_idle eski kalsa bile time_busy > time_idle ise çalışıyor görünmeli
	var yeni_busy := int(simdi * 1000.0) - 5000
	var eski_idle := yeni_busy - 60000
	var sql_tur2 := "UPDATE session_v2 SET time_idle = %d, time_busy = %d, time_updated = %d WHERE id = 'ses_idle';\n" % [eski_idle, yeni_busy, yeni_busy]
	esit("2. tur time_busy > time_idle güncellendi", _sqlite_calistir(db_yol, sql_tur2), 0)
	var ms2 := _mudurlar(a.tara(simdi))
	esit("2. tur hemen working olur", ms2["ses_idle"]["state"], "working")
	# 7 saat sonraki taramada tamamlanan yönetici away olur, eski işçi masada kalmaz
	var sql_w_eski := "INSERT INTO session_v2 (id,parent_id,directory,title,agent,model,time_created,time_updated,time_idle,idle_outcome,time_busy) VALUES ('ses_old_w','ses_idle','/tmp/OpenCodeFixture/tamam','Eski işçi','test',null,1999995000000,1999995100000,1999995100000,'succeeded',1999995000000);\n"
	esit("eski işçi fikstüre eklendi", _sqlite_calistir(db_yol, sql_w_eski), 0)
	var ms3 := _mudurlar(a.tara(simdi + 7.0 * 3600.0))
	esit("7 saat sonra idle oturum away olur", ms3["ses_failed"]["state"], "away")
	esit("3 saatten eski bitmiş/uyuyan işçi ofisten ayrılır", ms3["ses_idle"]["workers"].size(), 0)
	# Geçici SQLite okuma hatasında önceki oturumlar ve Puantaj kayıtları silinmez
	var gecici_test = A.new({"db": db_yol, "komut": ""})
	var ilk_gecici: Array = gecici_test.tara(simdi)
	esit("geçici hata öncesi 5 oturum var", ilk_gecici.size(), 5)
	var yedek_yedek := gecici_test._gecici_hata_yedegi(db_yol, simdi + 7.0 * 3600.0)
	esit("geçici hata sonrası son iyi oturumlar korunur", yedek_yedek.size(), 5)
	esit("geçici hata sonrası bellekten zaman eşikleri güncellenir", _mudurlar(yedek_yedek)["ses_failed"]["state"], "away")
	esit("Puantaj kayıtları geçici hatada silinmez", gecici_test.puantaj_kayitlari().is_empty(), false)
	gecici_test.kapat()
	a.kapat()


func _sil(yol: String) -> void:
	if not DirAccess.dir_exists_absolute(yol):
		return
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f2 in da.get_files():
		da.remove(f2)
	DirAccess.remove_absolute(yol)
