extends SceneTree
## v10.4 E6: HookKopru (hook köprüsü) headless testi. $G --headless --path . --script res://tests/test_hook_kopru.gd
## GERÇEK ~/.claude/settings.json'a dokunmaz: her senaryo OFIS_HOOK_SETTINGS = geçici dosya (senaryo f hariç: override YOK, yazma hata vermeli).

var sonuc: Array = []
var kok := ""

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yaz(yol: String, bayt: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_buffer(bayt)
	f.close()

func _oku_bayt(yol: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(yol)

func _ayar(ad: String) -> String:
	var y := kok + "/" + ad + "/settings.json"
	OS.set_environment("OFIS_HOOK_SETTINGS", y)
	OS.set_environment("OFIS_HOOK_KLASOR", kok + "/" + ad + "/hook")
	OS.set_environment("OFIS_HOOK_YEDEK", kok + "/" + ad + "/yedek")
	return y

func _isaretli_say(veri: Dictionary) -> int:
	var n := 0
	var hooks = veri.get("hooks", {})
	if hooks is Dictionary:
		for olay in hooks.values():
			for g in olay:
				for h in g.get("hooks", []):
					if String(h.get("command", "")).find(HookKopru.ISARET) >= 0:
						n += 1
	return n

func _json(yol: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(yol))

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

const ORNEK := "{\n  \"model\": \"opus\",\n  \"cleanupPeriodDays\": 30,\n  \"adi\": \"Şirket Ünal\",\n  \"permissions\": {\"allow\": [\"Bash(git status)\"], \"deny\": []},\n  \"nested\": {\"a\": {\"b\": [1, 2.5, {\"c\": 7}], \"ok\": true}, \"nul\": null},\n  \"hooks\": {\n    \"Stop\": [{\"matcher\": \"\", \"hooks\": [{\"type\": \"command\", \"command\": \"echo bitti\", \"timeout\": 30}]}],\n    \"Notification\": [{\"matcher\": \"idle_prompt\", \"hooks\": [{\"type\": \"command\", \"command\": \"echo bos\"}]}]\n  }\n}\n"

func _initialize() -> void:
	OS.set_environment("OFIS_TEST", "1")
	kok = PlatformYol.gecici() + "/ofis_hook_test_%d" % Time.get_ticks_msec()
	_sil(kok)
	DirAccess.make_dir_recursive_absolute(kok)
	var gercek := PlatformYol.ev() + "/.claude/settings.json"
	var gercek_once := FileAccess.file_exists(gercek)

	# (a) dosya yok -> ac -> iki girdi -> kapat -> dosya yok
	var y := _ayar("a")
	_kontrol("a: önizleme dosya yok, hata yok", not HookKopru.onizle_ac()["simdi_var"] and HookKopru.onizle_ac()["hata"] == "" and String(HookKopru.onizle_ac()["eklenecek_metin"]).find("overtime-hook") >= 0)
	_kontrol("a: ac() hatasız", HookKopru.ac() == "")
	var v = _json(y)
	_kontrol("a: dosya oluştu, iki işaretli girdi", v is Dictionary and _isaretli_say(v) == 2)
	_kontrol("a: PermissionRequest matcher '' + Notification matcher permission_prompt", v["hooks"]["PermissionRequest"][0]["matcher"] == "" and v["hooks"]["Notification"][0]["matcher"] == "permission_prompt")
	var h0: Dictionary = v["hooks"]["PermissionRequest"][0]["hooks"][0]
	_kontrol("a: shell=powershell async=true timeout=10, komutta kişisel yol yok", h0["shell"] == "powershell" and h0["async"] == true and int(h0["timeout"]) == 10 and String(h0["command"]).find("C:\\") < 0 and String(h0["command"]).find("Users") < 0)
	_kontrol("a: ham metinde 'timeout\": 10' tam sayı", FileAccess.get_file_as_string(y).find("\"timeout\": 10,") >= 0 or FileAccess.get_file_as_string(y).find("\"timeout\": 10\n") >= 0)
	_kontrol("a: acik_mi() true", HookKopru.acik_mi())
	_kontrol("a: biriktirme klasörü oluştu", DirAccess.dir_exists_absolute(HookKopru.klasor()))
	_kontrol("a: önizleme kapat geri_yukle=true", HookKopru.onizle_kapat()["geri_yukle"] == true)
	_kontrol("a: kapat() hatasız", HookKopru.kapat() == "")
	_kontrol("a: dosya silindi, klasör ve yedek silindi, acik_mi false", not FileAccess.file_exists(y) and not DirAccess.dir_exists_absolute(HookKopru.klasor()) and not FileAccess.file_exists(HookKopru.yedek_klasoru() + "/meta.json") and not HookKopru.acik_mi())

	# (b) örnek dosya
	y = _ayar("b")
	var orijinal := ORNEK.to_utf8_buffer()
	_yaz(y, orijinal)
	_kontrol("b: ac() hatasız", HookKopru.ac() == "")
	var ham := FileAccess.get_file_as_string(y)
	_kontrol("b: 30 tam sayı (30.0 yok), 'ş' korundu, '\\u' kaçışı yok", ham.find("\"cleanupPeriodDays\": 30,") >= 0 and ham.find("30.0") < 0 and ham.find("Şirket Ünal") >= 0 and ham.find("\\u") < 0 and ham.find("2.5") >= 0)
	v = _json(y)
	_kontrol("b: iki girdi, kullanıcı hook'ları (Stop + idle_prompt) duruyor", _isaretli_say(v) == 2 and v["hooks"]["Stop"].size() == 1 and v["hooks"]["Notification"].size() == 2 and v["hooks"]["Notification"][0]["matcher"] == "idle_prompt")
	var d_ac: Dictionary = HookKopru.tamsayi_duzelt(v.duplicate(true))
	HookKopru._cikar(d_ac)
	var d_or: Dictionary = HookKopru.tamsayi_duzelt(JSON.parse_string(ORNEK))
	_kontrol("b: bizimkiler çıkarılınca içerik anlamca orijinalle aynı", JSON.stringify(d_ac, "", true) == JSON.stringify(d_or, "", true))
	_kontrol("b: anahtar sırası korundu", FileAccess.get_file_as_string(y).find("\"model\"") < FileAccess.get_file_as_string(y).find("\"hooks\""))
	_kontrol("b: kapat() hatasız", HookKopru.kapat() == "")
	_kontrol("b: baytlar BİREBİR aynı", _oku_bayt(y) == orijinal)

	# (c) ac -> kullanıcı yeni anahtar ekler -> kapat
	y = _ayar("c")
	_yaz(y, orijinal)
	_kontrol("c: ac() hatasız", HookKopru.ac() == "")
	v = _json(y)
	v["yeniAnahtar"] = {"x": 5}
	v["hooks"]["PreToolUse"] = [{"matcher": "Bash", "hooks": [{"type": "command", "command": "echo on"}]}]
	_yaz(y, JSON.stringify(v, "  ").to_utf8_buffer())
	_kontrol("c: önizleme kapat geri_yukle=false (kullanıcı düzenledi)", HookKopru.onizle_kapat()["geri_yukle"] == false)
	_kontrol("c: kapat() hatasız", HookKopru.kapat() == "")
	var v2 = _json(y)
	_kontrol("c: bizimkiler gitti", _isaretli_say(v2) == 0 and not HookKopru.acik_mi())
	_kontrol("c: kullanıcı anahtarı + diğer hook'lar kaldı", v2["yeniAnahtar"]["x"] == 5 and v2["hooks"].has("PreToolUse") and v2["hooks"]["Stop"].size() == 1 and v2["hooks"]["Notification"].size() == 1 and v2["hooks"]["Notification"][0]["matcher"] == "idle_prompt" and v2["model"] == "opus")
	_kontrol("c: tam sayı biçimi korundu (30.0 yok)", FileAccess.get_file_as_string(y).find("30.0") < 0)
	# c2: yalnız bizimkiler + kullanıcı anahtarı -> boş hooks kalkar
	y = _ayar("c2")
	_yaz(y, "{\"a\": 1}".to_utf8_buffer())
	HookKopru.ac()
	v = _json(y)
	v["b"] = 2
	_yaz(y, JSON.stringify(v, "  ").to_utf8_buffer())
	HookKopru.kapat()
	v2 = _json(y)
	_kontrol("c2: boşalan hooks kaldırıldı, a/b duruyor", v2 is Dictionary and not v2.has("hooks") and int(v2["a"]) == 1 and int(v2["b"]) == 2)

	# (d) bozuk JSON
	y = _ayar("d")
	var boz := "{\"a\": 1,, bozuk".to_utf8_buffer()
	_yaz(y, boz)
	_kontrol("d: önizleme hata verir", HookKopru.onizle_ac()["hata"] != "")
	_kontrol("d: ac() hata döner", HookKopru.ac() != "")
	_kontrol("d: baytlar aynı, yedek/klasör oluşmadı", _oku_bayt(y) == boz and not DirAccess.dir_exists_absolute(HookKopru.klasor()) and not FileAccess.file_exists(HookKopru.yedek_klasoru() + "/meta.json"))
	_yaz(y, "[1, 2]".to_utf8_buffer())
	_kontrol("d2: kök sözlük değil -> hata, dosya aynı", HookKopru.ac() != "" and _oku_bayt(y) == "[1, 2]".to_utf8_buffer())

	# (e) iki kez ac
	y = _ayar("e")
	_yaz(y, orijinal)
	HookKopru.ac()
	var once := _oku_bayt(y)
	var ac2 := HookKopru.ac()
	_kontrol("e: ikinci ac() hatasız, dosya değişmedi, girdi tekrarı yok (2)", ac2 == "" and _oku_bayt(y) == once and _isaretli_say(_json(y)) == 2)
	_kontrol("e: ikinci ac sonrası kapat yine bayt bayt geri verir", HookKopru.kapat() == "" and _oku_bayt(y) == orijinal)

	# (f) OFIS_TEST=1 + override yok
	OS.set_environment("OFIS_HOOK_SETTINGS", "")
	OS.set_environment("OFIS_HOOK_KLASOR", "")
	OS.set_environment("OFIS_HOOK_YEDEK", "")
	var fh := HookKopru.ac()
	var fk := HookKopru.kapat()
	_kontrol("f: override yok -> ac() ve kapat() hata, acik_mi() false", fh != "" and fk != "" and not HookKopru.acik_mi())
	_kontrol("f: gerçek settings.json durumu değişmedi (oluşmadı)", FileAccess.file_exists(gercek) == gercek_once and not FileAccess.file_exists(gercek))
	_kontrol("f: yedek klasörü test varsayılanı", HookKopru.yedek_klasoru() == "user://hook_kopru_test")

	# (g) oku
	_ayar("g")
	var kl := HookKopru.klasor()
	DirAccess.make_dir_recursive_absolute(kl)
	var simdi := Time.get_unix_time_from_system()
	var pr := {"session_id": "sidA", "hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "npm test", "description": "Testleri çalıştır"}, "cwd": "C:/x/proje"}
	var nt := {"session_id": "sidA", "hook_event_name": "Notification", "notification_type": "permission_prompt", "message": "Claude needs your permission to use Bash"}
	_yaz(kl + "/p1.json", JSON.stringify(pr).to_utf8_buffer())
	_yaz(kl + "/n1.json", JSON.stringify(nt).to_utf8_buffer())
	var hk := HookKopru.new()
	var ol := hk.oku(simdi)
	_kontrol("g: PermissionRequest + Notification aynı sid -> 1 olay (%d)" % ol.size(), ol.size() == 1)
	_kontrol("g: olay alanları (sid, PermissionRequest, Bash, ozet=description)", ol.size() == 1 and ol[0]["sid"] == "sidA" and ol[0]["olay"] == "PermissionRequest" and ol[0]["arac"] == "Bash" and ol[0]["ozet"] == "Testleri çalıştır" and ol[0]["cwd"] == "C:/x/proje")
	_kontrol("g: dosyalar silindi", DirAccess.get_files_at(kl).size() == 0)
	# yalnız Notification
	_yaz(kl + "/n2.json", JSON.stringify({"session_id": "sidB", "hook_event_name": "Notification", "message": "Claude needs your permission\nto use Edit"}).to_utf8_buffer())
	ol = hk.oku(simdi)
	_kontrol("g: yalnız Notification -> 1 olay, ozet=message tek satır", ol.size() == 1 and ol[0]["sid"] == "sidB" and ol[0]["arac"] == "" and ol[0]["ozet"] == "Claude needs your permission to use Edit")
	# aynı sid ikinci bağımsız istem (PermissionRequest + PermissionRequest) birleşmez
	_yaz(kl + "/p2.json", JSON.stringify(pr).to_utf8_buffer())
	_yaz(kl + "/p3.json", JSON.stringify(pr).to_utf8_buffer())
	ol = hk.oku(simdi)
	_kontrol("g: iki ayrı PermissionRequest birleşmez (%d)" % ol.size(), ol.size() == 2)
	# ozet seçimi / kırpma
	var uzun := "komut satiri " + "x".repeat(200) + "\nikinci"
	_yaz(kl + "/p4.json", JSON.stringify({"session_id": "sidC", "hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": uzun}}).to_utf8_buffer())
	_yaz(kl + "/p5.json", JSON.stringify({"session_id": "sidD", "hook_event_name": "PermissionRequest", "tool_name": "Write", "tool_input": {"file_path": "C:/a/b.txt"}}).to_utf8_buffer())
	_yaz(kl + "/p6.json", JSON.stringify({"session_id": "sidE", "hook_event_name": "PermissionRequest", "tool_name": "WebFetch", "tool_input": {"url": "https://example.com"}}).to_utf8_buffer())
	ol = hk.oku(simdi)
	var oz := {}
	for e in ol:
		oz[e["sid"]] = e["ozet"]
	_kontrol("g: ozet ≤80, tek satır, '...' ile kırpıldı", oz.has("sidC") and String(oz["sidC"]).length() <= 80 and String(oz["sidC"]).find("\n") < 0 and String(oz["sidC"]).ends_with("..."))
	_kontrol("g: ozet file_path / url yedekleri", oz.get("sidD", "") == "C:/a/b.txt" and oz.get("sidE", "") == "https://example.com")
	# bozuk
	_yaz(kl + "/boz.json", "{bozuk".to_utf8_buffer())
	ol = hk.oku(simdi)
	_kontrol("g: yeni (yarım olabilir) bozuk dosya hemen silinmez", FileAccess.file_exists(kl + "/boz.json") and hk.bozuk == 0)
	ol = hk.oku(simdi + 10.0)
	_kontrol("g: bozuk dosya sayıldı (bozuk=1) ve silindi, olay yok", hk.bozuk == 1 and not FileAccess.file_exists(kl + "/boz.json") and ol.size() == 0)
	# eski
	_yaz(kl + "/eski.json", JSON.stringify(pr).to_utf8_buffer())
	ol = hk.oku(simdi + 700.0)
	_kontrol("g: 10 dk'dan eski dosya gösterilmeden silindi", ol.size() == 0 and not FileAccess.file_exists(kl + "/eski.json") and hk.bozuk == 1)
	_kontrol("g: klasör boş", DirAccess.get_files_at(kl).size() == 0)
	_kontrol("g: klasör yoksa oku() boş döner", (func():
		OS.set_environment("OFIS_HOOK_KLASOR", kok + "/yok_klasor")
		return HookKopru.new().oku(simdi).size() == 0).call())

	_kontrol("gerçek settings.json hâlâ yok", FileAccess.file_exists(gercek) == gercek_once and not FileAccess.file_exists(gercek))
	_sil(kok)
	_sil(ProjectSettings.globalize_path("user://hook_kopru_test"))
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)
