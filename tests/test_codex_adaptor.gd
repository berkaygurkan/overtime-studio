extends SceneTree
## Çalıştır: godot --headless --path . --script res://tests/test_codex_adaptor.gd

const CodexAdaptor = preload("res://scripts/codex_adaptor.gd")
const FIKSTUR := "res://tests/fixtures/codex"
const TEST_KOK := "user://codex_adaptor_test/kok"
const SIMDI := 1795780800.0  ## 2026-11-27T12:00:00Z
const GUN := "2026-11-27"

var hata := 0


func _init() -> void:
	_sil(TEST_KOK.get_base_dir())
	_normalize_testleri()
	_artimli_testleri()
	_esik_testleri()
	_saat_dilimi_testi()
	_sil(TEST_KOK.get_base_dir())
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _id(liste: Array, kimlik: String) -> Dictionary:
	for kayit in liste:
		var o: Dictionary = kayit.get("m", {}) if kayit.has("m") else kayit
		if String(o.get("id", "")) == kimlik:
			return o
	return {}


func _kayit(liste: Array, anahtar: String) -> Dictionary:
	for k in liste:
		if String(k.get("anahtar", "")) == anahtar:
			return k.get("kayit", {})
	return {}


func _kopyala(kaynak: String, hedef: String) -> void:
	DirAccess.make_dir_recursive_absolute(hedef)
	var da := DirAccess.open(kaynak)
	for alt in da.get_directories():
		_kopyala(kaynak + "/" + alt, hedef + "/" + alt)
	for ad in da.get_files():
		var f := FileAccess.open(hedef + "/" + ad, FileAccess.WRITE)
		f.store_buffer(FileAccess.get_file_as_bytes(kaynak + "/" + ad))
		f.close()


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for alt in da.get_directories():
		_sil(yol.trim_suffix("/") + "/" + alt)
	for ad in da.get_files():
		da.remove(ad)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(yol))


func _ekle(yol: String, metin: String) -> void:
	var f := FileAccess.open(yol, FileAccess.READ_WRITE)
	f.seek_end()
	f.store_string(metin)
	f.close()


func _normalize_testleri() -> void:
	print("== normalize + Puantaj")
	var a := CodexAdaptor.new({"kok": FIKSTUR, "komut": "/__disabled__/codex", "masaustu_etkin": false})
	var liste := a.tara(SIMDI)
	esit("müdür sayısı", liste.size(), 2)
	esit("Okuyucu sözleşme wrapper", liste[0].has("m") and liste[0].has("proje") and liste[0].has("mt"), true)
	var parent := _id(liste, "codex:parent-001")
	var waiting := _id(liste, "codex:waiting-001")
	esit("parent bulundu", not parent.is_empty(), true)
	esit("parent native_id", parent.get("native_id", ""), "parent-001")
	esit("parent provider", parent.get("provider", ""), "codex")
	esit("parent title ilk kullanıcı metni", parent.get("title", ""), "Sanitized parent task")
	esit("parent cwd", parent.get("_cwd", ""), "/sanitized/codex-project")
	esit("parent son istek", parent.get("_son_istek", ""), "Sanitized parent task")
	esit("parent kendi turu bitti", parent.get("tur_bitti", false), true)
	esit("parent aktif child ile delegating", parent.get("state", ""), "delegating")
	esit("parent güncel iş", parent.get("guncel_is", ""), "Sanitized parent turn complete.")
	esit("parent context", [parent.get("context_window", 0), parent.get("context_tokens", 0)], [128000, 3000])
	esit("parent workers", parent.get("workers", []).size(), 1)
	var child: Dictionary = parent.get("workers", [])[0] if parent.get("workers", []).size() == 1 else {}
	esit("child id", child.get("id", ""), "codex:child-001")
	esit("child parenta bağlı", child.get("native_id", ""), "child-001")
	esit("child tip", child.get("type", ""), "fixture-worker")
	esit("child nickname", child.get("agent_nickname", ""), "Fixture Worker")
	esit("child working", child.get("state", ""), "working")
	esit("child araç", [child.get("tool_count", 0), child.get("last_tool", "")], [1, "read_file"])
	esit("child context", child.get("context_window", 0), 64000)
	esit("request_user_input waiting", waiting.get("state", ""), "waiting")
	esit("waiting soru", waiting.get("soru", ""), "Continue with sanitized option A?")
	esit("waiting title", waiting.get("title", ""), "Sanitized approval request")
	esit("eski/compressed rollout yok", [_id(liste, "codex:old-001").is_empty(), _id(liste, "codex:compressed-001").is_empty()], [true, true])
	esit("komut yoksa hedef kapalı", parent.get("hedef", {}).get("acilabilir", true), false)
	esit("hedef args", parent.get("hedef", {}).get("args", []), ["resume", "parent-001", "--cd", "/sanitized/codex-project"])
	esit("hedef native id", parent.get("hedef", {}).get("native_id", ""), "parent-001")
	esit("durum güveni", parent.get("durum_guveni", ""), "kesin")

	var kayitlar := a.puantaj_kayitlari()
	var rp := _kayit(kayitlar, "codex:parent-001")
	var rc := _kayit(kayitlar, "codex:child-001")
	esit("Puantaj parent tip", rp.get("t", ""), "m")
	esit("Puantaj parent anahtar", not rp.is_empty(), true)
	esit("Puantaj parent içerik", [rp.get("baslik", ""), rp.get("ilk_istek", ""), rp.get("son_istek", ""), rp.get("cwd", "")],
		["Sanitized parent task", "Sanitized parent task", "Sanitized parent task", "/sanitized/codex-project"])
	esit("Puantaj parent tur bir kez", rp.get("sayac", {}).get(GUN, {}).get("tur", -1), 1)
	esit("Puantaj parent araç", rp.get("sayac", {}).get(GUN, {}).get("arac", -1), 1)
	esit("Puantaj parent mesaj", rp.get("mesaj", []).size(), 1)
	esit("Puantaj parent kapalı tur", rp.get("tur", []).size(), 1)
	esit("Puantaj parent şirket boş", rp.get("sirket", ""), "")
	esit("Puantaj sağlayıcı işareti", rp.get("saglayici", false), true)
	esit("Puantaj child tip", rc.get("t", ""), "i")
	esit("Puantaj child ana synthetic key", rc.get("ana", ""), "codex:parent-001")
	esit("Puantaj child agent/desc", [rc.get("agent", ""), rc.get("desc", "")], ["fixture-worker", "Fixture Worker"])
	esit("Puantaj child araç", rc.get("sayac", {}).get(GUN, {}).get("arac", -1), 1)
	esit("Puantaj child bitmedi", rc.get("bitti", true), false)
	a.kapat()


func _artimli_testleri() -> void:
	print("== artımlı offset/partial")
	_kopyala(FIKSTUR, TEST_KOK)
	var a := CodexAdaptor.new({"kok": TEST_KOK, "komut_etkin": false})
	a.tara(SIMDI)
	var ilk_imza := JSON.stringify(a._kayitlar).hash()
	a.tara(SIMDI + 2.0)
	esit("değişiklik yok kayıt imzası", JSON.stringify(a._kayitlar).hash(), ilk_imza)
	esit("değişiklik yok okunan bayt", a.okunan_bayt, 0)

	var child_yol := TEST_KOK + "/2026/11/27/rollout-2026-11-27T11-00-00-child-001.jsonl"
	var child_ek := "{\"timestamp\":\"2026-11-27T12:00:30.000Z\",\"type\":\"response_item\",\"payload\":{\"type\":\"function_call\",\"name\":\"shell_command\",\"call_id\":\"call-child-2\",\"arguments\":\"{}\"}}\n" \
		+ "{\"timestamp\":\"2026-11-27T12:00:40.000Z\",\"type\":\"response_item\",\"payload\":{\"type\":\"function_call_output\",\"call_id\":\"call-child-2\",\"output\":\"ok\"}}\n" \
		+ "{\"timestamp\":\"2026-11-27T12:00:50.000Z\",\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"turn-child-1\"}}\n"
	_ekle(child_yol, child_ek)
	a.tara(SIMDI + 60.0)
	esit("artımlı yalnız eklenen bayt", a.okunan_bayt, child_ek.to_utf8_buffer().size())
	var parent := _id(a.tara(SIMDI + 60.0), "codex:parent-001")
	var child: Dictionary = parent.get("workers", [])[0]
	esit("child ikinci araç", child.get("tool_count", 0), 2)
	esit("child complete done", child.get("state", ""), "done")
	esit("parent araç sayısı sabit", _kayit(a.puantaj_kayitlari(), "codex:parent-001").get("sayac", {}).get(GUN, {}).get("arac", -1), 1)
	esit("child Puantaj bitti", _kayit(a.puantaj_kayitlari(), "codex:child-001").get("bitti", false), true)

	var parent_yol := TEST_KOK + "/2026/11/27/rollout-2026-11-27T10-00-00-parent-001.jsonl"
	var tam_satir := "{\"timestamp\":\"2026-11-27T12:01:00.000Z\",\"type\":\"response_item\",\"payload\":{\"type\":\"function_call\",\"name\":\"write_file\",\"call_id\":\"call-parent-2\",\"arguments\":\"{}\"}}\n"
	var bolum := 73
	_ekle(parent_yol, tam_satir.substr(0, bolum))
	a.tara(SIMDI + 60.0)
	esit("yarım satır sayılmadı", _kayit(a.puantaj_kayitlari(), "codex:parent-001").get("sayac", {}).get(GUN, {}).get("arac", -1), 1)
	var onbellek: Dictionary = a._dosya_onbellegi.get(parent_yol, {})
	esit("yarım satır partial saklandı", onbellek.get("partial", PackedByteArray()).size() > 0, true)
	esit("partial ofset dosya sonu", int(onbellek.get("offset", -1)), int(onbellek.get("size", -2)))
	var kalan := tam_satir.substr(bolum)
	_ekle(parent_yol, kalan)
	a.tara(SIMDI + 60.0)
	esit("tamamlanan satır yalnız kalan bayt", a.okunan_bayt, kalan.to_utf8_buffer().size())
	esit("tamamlanan satır araç +1", _kayit(a.puantaj_kayitlari(), "codex:parent-001").get("sayac", {}).get(GUN, {}).get("arac", -1), 2)
	var imza := JSON.stringify(a._kayitlar).hash()
	a.tara(SIMDI + 60.0)
	esit("ikinci tarama double-count yok", JSON.stringify(a._kayitlar).hash(), imza)
	esit("ikinci tarama okuma yok", a.okunan_bayt, 0)
	a.kapat()


func _esik_testleri() -> void:
	print("== stale/away eşikleri")
	var a := CodexAdaptor.new({"kok": FIKSTUR, "komut": "/__disabled__/codex", "masaustu_etkin": false})
	var on_dk := _id(a.tara(SIMDI + 10.0 * 60.0), "codex:parent-001")
	esit("10 dk child stale", on_dk.get("workers", [])[0].get("state", ""), "stale")
	esit("10 dk parent idle", on_dk.get("state", ""), "idle")
	var yedi_saat := _id(a.tara(SIMDI + 7.0 * 3600.0), "codex:parent-001")
	esit("7 saat parent away", yedi_saat.get("state", ""), "away")
	a.kapat()


func _saat_dilimi_testi() -> void:
	print("== yerel gece yarısı saat dilimi (+1 gün klasörü)")
	var tz_kok := TEST_KOK.get_base_dir() + "/tz_kok"
	_sil(tz_kok)
	var yol := tz_kok + "/2026/11/28/rollout-2026-11-28T01-06-00-tz-001.jsonl"
	var icerik := "{\"timestamp\":\"2026-11-27T22:06:00.000Z\",\"type\":\"session_meta\",\"payload\":{\"id\":\"tz-001\",\"cwd\":\"/tmp/BuildingAcoustics\",\"model\":\"gpt-5\"}}\n" \
		+ "{\"timestamp\":\"2026-11-27T22:06:05.000Z\",\"type\":\"response_item\",\"payload\":{\"type\":\"message\",\"role\":\"user\",\"content\":[{\"type\":\"input_text\",\"text\":\"Kavsak analizini yap\"}]}}\n"
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_string(icerik)
	f.close()
	var a := CodexAdaptor.new({"kok": tz_kok, "komut": "/__disabled__/codex", "masaustu_etkin": false})
	var simdi_utc_2208 := SIMDI + 10.0 * 3600.0 + 8.0 * 60.0   # 2026-11-27T22:08:00Z = 2026-11-28T01:08:00+03:00
	var ot := _id(a.tara(simdi_utc_2208), "codex:tz-001")
	esit("UTC+3 gece yarısı sonrası ertesi gün klasöründeki oturum okundu", ot.get("id", ""), "codex:tz-001")
	esit("durum working", ot.get("state", ""), "working")
	a.kapat()
	_sil(tz_kok)


# SIMDI sabiti UTC gösteriminin insan okunur kopyası: 2026-11-27T12:00:00Z.
