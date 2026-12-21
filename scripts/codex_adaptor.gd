class_name CodexAdaptor
extends OturumAdaptor
## Codex CLI rollout JSONL okuyucusu. Kaynak dosyalara asla yazmaz.
## ~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl biçimini normalize müdür/işçi
## sözlüklerine ve Puantaj kayıtlarına çevirir.

const CALISIYOR_ESIK := 3.0 * 60.0
const ISCI_UYUKLUYOR := 5.0 * 60.0
const BEKLIYOR_PENCERESI := 3.0 * 3600.0
const BEKLEYEN_ARAC_ESKI := 3.0 * 3600.0
const ISCI_ARAC_ESKI := 1.0 * 3600.0
const KAYIT_ESIK_SN := 600.0

var kod := "codex"
var kok := ""
var komut := ""
var _komut_ayari := ""
var _komut_devre_disi := false
var _masaustu_etkin := true
var _dosya_onbellegi: Dictionary = {}   ## yol -> mtime/size/offset/partial + normalize durum
var _arsiv_db_imza := ""
var _arsiv_idler: Dictionary = {}
var okunan_bayt := 0
var okunan_dosya := 0


func _init(ayar: Dictionary = {}) -> void:
	etkin = bool(ayar.get("etkin", true))
	var kok_ayari := String(ayar.get("kok", ayar.get("root", ""))).strip_edges().replace("\\", "/").trim_suffix("/")
	if kok_ayari.begins_with("~/"):
		kok_ayari = PlatformYol.ev() + kok_ayari.substr(1)
	kok = kok_ayari if kok_ayari != "" else PlatformYol.codex_kok()
	_komut_ayari = String(ayar.get("komut", ayar.get("command", ""))).strip_edges()
	if _komut_ayari.begins_with("~/"):
		_komut_ayari = PlatformYol.ev() + _komut_ayari.substr(1)
	_komut_devre_disi = (not bool(ayar.get("komut_etkin", true))) or bool(ayar.get("command_enabled", true) == false)
	_masaustu_etkin = bool(ayar.get("masaustu_etkin", true)) and OS.get_environment("OFIS_TEST") != "1"
	_komutu_coz()


func tara(simdi: float = -1.0) -> Array:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	okunan_bayt = 0
	okunan_dosya = 0
	hata = ""
	if not etkin:
		_dosya_onbellegi.clear()
		_kayitlar.clear()
		return []
	if kok == "" or DirAccess.open(kok) == null:
		# Geçici bağlantı/kayıp mount: son iyi Puantaj kayıtlarını koru.
		hata = "oturum dizini bulunamadı: " + kok   # dil: yok (iç hata)
		return []

	var yollar := _gunluk_dosyalar(simdi)
	var gorulen := {}
	for yol in yollar:
		_dosyayi_oku(yol, simdi)
		gorulen[yol] = true
	# Yeni bir alt agentin ana rollout'u 30 gün penceresinin dışında olabilir.
	var bilinen := {}
	for yol in _dosya_onbellegi:
		bilinen[String(_dosya_onbellegi[yol]["native_id"])] = true
	var eksik_ebeveynler: Array = []
	for yol in _dosya_onbellegi:
		var d: Dictionary = _dosya_onbellegi[yol]
		var parent := String(d.get("parent_id", ""))
		if parent != "" and not bilinen.has(parent) and not (parent in eksik_ebeveynler):
			eksik_ebeveynler.append(parent)
	for parent in eksik_ebeveynler:
		var pyol := _ebeveyn_dosyasi_bul(String(parent), 0)
		if pyol != "":
			_dosyayi_oku(pyol, simdi)
			gorulen[pyol] = true
	for yol in _dosya_onbellegi.keys():
		if not gorulen.has(yol):
			_dosya_onbellegi.erase(yol)

	var durumlar := _benzersiz_durumlar()
	var arsiv := _arsivlenmis_id_seti()
	if not arsiv.is_empty():
		var suzulmus: Array = []
		for d in durumlar:
			var nid := String(d.get("native_id", ""))
			var pid := String(d.get("parent_id", ""))
			if not arsiv.has(nid) and (pid == "" or not arsiv.has(pid)):
				suzulmus.append(d)
		durumlar = suzulmus
	_kayitlar.clear()
	_kayitlari_doldur(durumlar)
	return _normalize_oturumlar(durumlar, simdi)


func _arsivlenmis_id_seti() -> Dictionary:
	if kok == "":
		return {}
	var kok_taban := kok.trim_suffix("/")
	var slash := kok_taban.rfind("/")
	if slash <= 0:
		return {}
	var db_yol := kok_taban.substr(0, slash) + "/state_5.sqlite"
	if not FileAccess.file_exists(db_yol):
		_arsiv_db_imza = ""
		_arsiv_idler.clear()
		return {}
	var mt := FileAccess.get_modified_time(db_yol)
	var wal := db_yol + "-wal"
	var wmt := FileAccess.get_modified_time(wal) if FileAccess.file_exists(wal) else 0
	var imza := "%s:%s" % [str(mt), str(wmt)]
	if imza == _arsiv_db_imza:
		return _arsiv_idler
	var sqlite3 := OturumAdaptor.komut_coz("sqlite3", ["/usr/bin/sqlite3"]) if OS.get_name() == "macOS" else OturumAdaptor.komut_coz("sqlite3", [])
	if sqlite3 == "":
		return _arsiv_idler
	var wal_var := FileAccess.file_exists(wal)
	var hedef := ("file:" + db_yol.replace("%", "%25").replace(" ", "%20").replace("?", "%3F").replace("#", "%23") + "?immutable=1") if not wal_var else db_yol
	var args := PackedStringArray([hedef, ".mode json", "SELECT id FROM threads WHERE archived = 1"]) if not wal_var else PackedStringArray(["-readonly", hedef, ".timeout 1000", ".mode json", "SELECT id FROM threads WHERE archived = 1"])
	var output: Array = []
	if OS.execute(sqlite3, args, output) != 0:
		return _arsiv_idler
	var txt := "".join(output).strip_edges()
	var parsed: Variant = [] if txt == "" else JSON.parse_string(txt)
	if not (parsed is Array):
		return _arsiv_idler
	var yeni: Dictionary = {}
	for row in parsed:
		if row is Dictionary and String(row.get("id", "")) != "":
			yeni[String(row["id"])] = true
	_arsiv_db_imza = imza
	_arsiv_idler = yeni
	return _arsiv_idler


func kapat() -> void:
	_dosya_onbellegi.clear()
	_kayitlar.clear()
	_taranmis = false


func _komutu_coz() -> void:
	komut = ""
	if _komut_devre_disi:
		return
	if _komut_ayari != "":
		# Açık yol/komut verildiyse kullanıcı tercihini başka adayla ezmeyiz.
		komut = OturumAdaptor.komut_coz(_komut_ayari)
		return
	var adaylar := [
		"/opt/homebrew/bin/codex",
		"/usr/local/bin/codex",
		PlatformYol.ev() + "/.local/bin/codex",
		PlatformYol.ev() + "/.npm-global/bin/codex",
	]
	komut = OturumAdaptor.komut_coz("codex", adaylar)


func _gunluk_dosyalar(simdi: float) -> Array:
	var sonuc: Array = []
	var alt_sinir := simdi - GUNLUK_PENCERE
	# Yerel saat UTC'nin ilerisindeyse (ör. UTC+3'te 00:00–02:59), Codex bugünkü yerel gün klasörünü (+1 gün) yazar.
	var bakilan_yollar := {}
	for gun in range(-1, 32):
		var ts := simdi - float(gun) * 86400.0
		if ts < alt_sinir:
			continue
		var tarih := Time.get_date_dict_from_unix_time(int(ts))
		var yol := "%s/%04d/%02d/%02d" % [kok, int(tarih["year"]), int(tarih["month"]), int(tarih["day"])]
		if not bakilan_yollar.has(yol):
			bakilan_yollar[yol] = true
			_dizindeki_rolloutlar(yol, sonuc)
	sonuc.sort()
	return sonuc


func _dizindeki_rolloutlar(dizin: String, cikti: Array) -> void:
	var da := DirAccess.open(dizin)
	if da == null:
		return
	for alt in da.get_directories():
		_dizindeki_rolloutlar(dizin.trim_suffix("/") + "/" + alt, cikti)
	for ad in da.get_files():
		# .jsonl.zst ve rollout olmayan dosyalar bilinçli olarak dışarıda.
		if ad.begins_with("rollout-") and ad.ends_with(".jsonl"):
			cikti.append((dizin.trim_suffix("/") + "/" + ad).simplify_path())


func _ebeveyn_dosyasi_bul(native_id: String, derinlik: int) -> String:
	if derinlik > 5:
		return ""
	return _ebeveyn_dosyasi_dizin(kok, native_id, derinlik)


func _ebeveyn_dosyasi_dizin(dizin: String, native_id: String, derinlik: int) -> String:
	if derinlik > 5:
		return ""
	var da := DirAccess.open(dizin)
	if da == null:
		return ""
	for ad in da.get_files():
		if ad.begins_with("rollout-") and ad.ends_with(".jsonl") and ad.contains(native_id):
			return dizin.trim_suffix("/") + "/" + ad
	if derinlik < 5:
		for alt in da.get_directories():
			var bulundu := _ebeveyn_dosyasi_dizin(dizin.trim_suffix("/") + "/" + alt, native_id, derinlik + 1)
			if bulundu != "":
				return bulundu
	return ""


func _dosyayi_oku(yol: String, simdi: float) -> void:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return
	var mt := float(FileAccess.get_modified_time(yol))
	var boyut := f.get_length()
	var d: Dictionary = _dosya_onbellegi.get(yol, {})
	var sifirdan := d.is_empty()
	if not sifirdan:
		var eski_boyut := int(d["size"])
		var eski_ofset := int(d["offset"])
		# Küçülme/kesme veya aynı boyutta içerik değişimi: özeti güvenle sıfırla.
		sifirdan = boyut < eski_boyut or boyut < eski_ofset or (boyut == eski_boyut and mt != float(d["mtime"]))
		if not sifirdan and boyut == eski_boyut and mt == float(d["mtime"]):
			f.close()
			return
	if sifirdan:
		d = _yeni_dosya_durumu(yol)

	var ofset := int(d["offset"])
	var pos := ofset
	if boyut > pos:
		f.seek(pos)
		var tampon := PackedByteArray(d["partial"])
		while pos < boyut:
			var ek := f.get_buffer(mini(1024 * 1024, boyut - pos))
			if ek.is_empty():
				break
			pos += ek.size()
			okunan_bayt += ek.size()
			tampon += ek
			_satirlari_isle(d, tampon, simdi)
			tampon = PackedByteArray(d["partial"])
		f.close()
		okunan_dosya += 1
	else:
		f.close()
	d["mtime"] = mt
	d["size"] = boyut
	d["offset"] = pos
	_dosya_onbellegi[yol] = d


func _yeni_dosya_durumu(yol: String) -> Dictionary:
	var yerel := _dosya_kimligi(yol)
	var pdir := String(yol).get_base_dir()
	return {
		"path": yol,
		"mtime": 0.0,
		"size": 0,
		"offset": 0,
		"partial": PackedByteArray(),
		"native_id": yerel,
		"parent_id": "",
		"is_child": false,
		"cwd": "",
		"agent_path": "",
		"agent_nickname": "",
		"model": "",
		"context_window": 0,
		"context_tokens": 0,
		"title": "",
		"ilk_istek": "",
		"son_istek": "",
		"last_text": "",
		"son_mesaj": "",
		"last_tool": "",
		"active_skill": "",
		"skills": [],
		"last_output": "",
		"soru": "",
		"started": 0.0,
		"last_active": 0.0,
		"tool_count": 0,
		"waiting": false,
		"waiting_id": "",
		"working": false,
		"turn_open": false,
		"tur_bitti": true,
		"son_tur_kaynak": "insan",
		"terminal": false,
		"aborted": false,
		"lifecycle": false,
		"pending_tools": {},
		"pending_tool_ts": {},
		"record": OturumAdaptor.kayit_yeni("m", pdir, KAYIT_ESIK_SN),
	}


func _dosya_kimligi(yol: String) -> String:
	var ad := String(yol).get_file().get_basename().trim_prefix("rollout-")
	var rx := RegEx.new()
	rx.compile("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
	var bul := rx.search(ad)
	return bul.get_string() if bul != null else ad


func _satirlari_isle(d: Dictionary, tampon: PackedByteArray, simdi: float) -> void:
	var bas := 0
	while true:
		var bit := tampon.find(10, bas)
		if bit < 0:
			break
		var bayt := tampon.slice(bas, bit)
		if bayt.size() > 0 and bayt[bayt.size() - 1] == 13:
			bayt = bayt.slice(0, bayt.size() - 1)
		if bayt.size() > 0:
			var satir: Variant = JSON.parse_string(bayt.get_string_from_utf8())
			if satir is Dictionary:
				_satiri_isle(d, satir, simdi)
		bas = bit + 1
	# Ofset dosya sonuna ilerler; yarım satır ayrı tutulup sonraki eklemele birleşir.
	d["partial"] = tampon.slice(bas)


func _satiri_isle(d: Dictionary, satir: Dictionary, simdi: float) -> void:
	var payload: Dictionary = satir.get("payload", {}) if satir.get("payload") is Dictionary else {}
	var ts := OturumAdaptor.zaman(satir.get("timestamp", satir.get("ts", "")), 0.0)
	if ts <= 0.0:
		ts = OturumAdaptor.zaman(payload.get("timestamp", ""), 0.0)
	if ts > 0.0:
		_etkinlik(d, ts, simdi)
	match String(satir.get("type", "")):
		"session_meta":
			_meta_isle(d, payload, ts, simdi)
		"response_item":
			_response_isle(d, payload, ts, simdi)
		"event_msg":
			_event_isle(d, payload, ts, simdi)
		"turn_context":
			_tur_baglanti(d, payload)


func _etkinlik(d: Dictionary, ts: float, simdi: float) -> void:
	if float(d["started"]) <= 0.0:
		d["started"] = ts
	d["last_active"] = maxf(float(d["last_active"]), minf(ts, simdi))
	OturumAdaptor.kayit_zaman(d["record"], ts)


func _meta_isle(d: Dictionary, p: Dictionary, ts: float, simdi: float) -> void:
	var native := String(p.get("id", p.get("session_id", "")))
	if native != "":
		d["native_id"] = native
	var cwd := String(p.get("cwd", ""))
	if cwd != "":
		d["cwd"] = cwd
		d["record"]["cwd"] = cwd
		d["record"]["pdir"] = cwd
	var source: Dictionary = p.get("source", {}) if p.get("source") is Dictionary else {}
	var sub: Dictionary = source.get("subagent", {}) if source.get("subagent") is Dictionary else {}
	var spawn: Dictionary = sub.get("thread_spawn", {}) if sub.get("thread_spawn") is Dictionary else {}
	var parent := String(spawn.get("parent_thread_id", sub.get("parent_thread_id", p.get("parent_thread_id", ""))))
	if parent != "":
		d["parent_id"] = parent
	d["is_child"] = parent != "" or not sub.is_empty()
	d["agent_path"] = _yol_metni(sub.get("agent_path", spawn.get("agent_path", p.get("agent_path", ""))))
	d["agent_nickname"] = String(sub.get("agent_nickname", spawn.get("agent_nickname", p.get("agent_nickname", ""))))
	d["model"] = String(p.get("model", ""))
	d["context_window"] = maxi(0, OturumAdaptor.tamsayi(p.get("context_window", p.get("model_context_window", 0))))
	d["record"]["t"] = "i" if bool(d["is_child"]) else "m"
	_baslik_guncelle(d)
	if ts <= 0.0:
		_etkinlik(d, simdi, simdi)


func _yol_metni(deger) -> String:
	if deger is String:
		return String(deger)
	if deger is Array:
		var parcalar: Array[String] = []
		for p in deger:
			parcalar.append(String(p))
		return "/".join(parcalar)
	return ""


func _response_isle(d: Dictionary, p: Dictionary, ts: float, simdi: float) -> void:
	match String(p.get("type", "")):
		"message":
			var rol := String(p.get("role", ""))
			var metin := _mesin_metin(p.get("content", p.get("text", "")))
			if rol == "user":
				if not _insan_metni_mi(metin):
					return
				_kullanici_mesaji(d, metin, ts, simdi)
			elif rol == "assistant":
				_asistan_mesaji(d, metin, String(p.get("phase", "")), ts, simdi)
		"agent_message":
			_asistan_mesaji(d, _mesin_metin(p.get("content", p.get("text", ""))), "", ts, simdi)
		"function_call", "custom_tool_call", "local_shell_call", "web_search_call":
			_arac_cagrisi(d, p, ts, simdi)
		"function_call_output", "custom_tool_call_output", "local_shell_call_output":
			_arac_sonucu(d, p, ts, simdi)


func _event_isle(d: Dictionary, p: Dictionary, ts: float, simdi: float) -> void:
	match String(p.get("type", "")):
		"task_started":
			_turu_baslat(d, ts, simdi)
		"task_complete":
			var metin_deger: Variant = p.get("last_agent_message", "")
			var metin := "" if metin_deger == null else String(metin_deger)
			if metin != "":
				_son_metni_guncelle(d, metin)
			_turu_bitir(d, ts, simdi, true)
		"turn_aborted":
			_turu_bitir(d, ts, simdi, false)
			d["aborted"] = true
		"request_user_input", "request_user_input_async":
			_girdi_bekle(d, p, ts, simdi)
		"token_count":
			_token_say(d, p)


func _mesin_metin(icerik) -> String:
	var metin := OturumAdaptor.metin_icerik(icerik)
	if metin == "" and icerik is Dictionary:
		metin = String(icerik.get("text", icerik.get("content", "")))
	return Yazi.duz(metin.strip_edges())


func _insan_metni_mi(metin: String) -> bool:
	if metin == "":
		return false
	var kucuk := metin.to_lower()
	for onek in ["<environment_context>", "<user_instructions>", "<turn_aborted>", "[request interrupted by user]"]:
		if kucuk.begins_with(onek):
			return false
	return true


func _kullanici_mesaji(d: Dictionary, metin: String, ts: float, simdi: float) -> void:
	if String(d["ilk_istek"]) == "":
		d["ilk_istek"] = metin
	d["son_istek"] = metin
	d["soru"] = ""
	d["waiting"] = false
	d["waiting_id"] = ""
	d["working"] = true
	d["turn_open"] = true
	d["tur_bitti"] = false
	d["terminal"] = false
	d["aborted"] = false
	d["record"]["son_istek"] = metin
	d["record"]["guncel"] = ""
	OturumAdaptor.kayit_mesaj(d["record"], ts, "user", metin)
	_baslik_guncelle(d)
	_etkinlik(d, ts, simdi)


func _asistan_mesaji(d: Dictionary, metin: String, faz: String, ts: float, simdi: float) -> void:
	if not bool(d["turn_open"]):
		_turu_baslat(d, ts, simdi)
	if metin != "":
		_son_metni_guncelle(d, metin)
	var final := faz == "final_answer"
	OturumAdaptor.kayit_mesaj(d["record"], ts, "assistant", metin, final)
	if final:
		d["turn_open"] = false
		d["working"] = false
		d["waiting"] = false
		d["waiting_id"] = ""
		d["tur_bitti"] = true
		d["terminal"] = true
		d["lifecycle"] = true
	else:
		d["working"] = true
		d["tur_bitti"] = false
	_etkinlik(d, ts, simdi)


func _son_metni_guncelle(d: Dictionary, metin: String) -> void:
	var temiz := Yazi.duz(metin.strip_edges())
	if temiz == "":
		return
	d["last_text"] = OturumAdaptor.kisalt(temiz, 240)
	d["son_mesaj"] = OturumAdaptor.kisalt(temiz, 400)
	d["record"]["guncel"] = d["son_mesaj"]


func _arac_cagrisi(d: Dictionary, p: Dictionary, ts: float, simdi: float) -> void:
	if not bool(d["turn_open"]):
		_turu_baslat(d, ts, simdi)
	var tip := String(p.get("type", ""))
	var ad := String(p.get("name", ""))
	if ad == "":
		match tip:
			"local_shell_call":
				ad = "shell_command"
			"web_search_call":
				ad = "web_search"
			_:
				ad = tip
	if ad == "":
		return
	var cagri := String(p.get("call_id", p.get("id", "")))
	d["last_tool"] = ad
	d["tool_count"] = int(d["tool_count"]) + 1
	var raw_args := String(p.get("arguments", p.get("input", "")))
	if raw_args.find("SKILL.md") >= 0 or raw_args.find("skill.md") >= 0:
		var srx := RegEx.new()
		srx.compile("skills/([^/\\\\\\s\"']+)/[Ss][Kk][Ii][Ll][Ll]\\.[Mm][Dd]")
		for sm in srx.search_all(raw_args.replace("\\", "/")):
			OturumAdaptor.skill_ekle(d, sm.get_string(1))
	d["working"] = true
	d["tur_bitti"] = false
	if cagri != "":
		d["pending_tools"][cagri] = ad
		d["pending_tool_ts"][cagri] = ts
	if ad in ["request_user_input", "request_user_input_async"]:
		_girdi_bekle(d, p, ts, simdi, cagri)
	else:
		d["record"]["guncel"] = ad
	OturumAdaptor.kayit_mesaj(d["record"], ts, "assistant", "", false, ad, true)
	_etkinlik(d, ts, simdi)


func _arac_sonucu(d: Dictionary, p: Dictionary, ts: float, simdi: float) -> void:
	var cagri := String(p.get("call_id", p.get("id", "")))
	var ad := String(d["pending_tools"].get(cagri, ""))
	d["pending_tools"].erase(cagri)
	d["pending_tool_ts"].erase(cagri)
	var cikti := _mesin_metin(p.get("output", p.get("content", "")))
	if cikti != "":
		d["last_output"] = OturumAdaptor.kisalt(cikti, 400)
	if ad in ["request_user_input", "request_user_input_async"] or (cagri != "" and cagri == String(d["waiting_id"])):
		d["waiting"] = false
		d["waiting_id"] = ""
		d["soru"] = ""
		d["working"] = bool(d["turn_open"])
		d["tur_bitti"] = not bool(d["turn_open"])
	OturumAdaptor.kayit_mesaj(d["record"], ts, "user", cikti, false, "", false, true)
	_etkinlik(d, ts, simdi)


func _turu_baslat(d: Dictionary, ts: float, simdi: float) -> void:
	d["working"] = true
	d["waiting"] = false
	d["waiting_id"] = ""
	d["turn_open"] = true
	d["tur_bitti"] = false
	d["terminal"] = false
	d["aborted"] = false
	d["lifecycle"] = true
	if float(d["record"]["acik"]) < 0.0:
		OturumAdaptor.kayit_seg_basla(d["record"], ts)
	else:
		OturumAdaptor.kayit_seg_uzat(d["record"], ts)
	OturumAdaptor.kayit_zaman(d["record"], ts)
	_etkinlik(d, ts, simdi)


func _turu_bitir(d: Dictionary, ts: float, simdi: float, tamamlandi: bool) -> void:
	var r: Dictionary = d["record"]
	if bool(d["turn_open"]) and tamamlandi:
		OturumAdaptor.kayit_mesaj(r, ts, "assistant", "", true)
	elif bool(d["turn_open"]):
		OturumAdaptor.kayit_zaman(r, ts)
		OturumAdaptor.kayit_seg_uzat(r, ts)
		OturumAdaptor.kayit_seg_kapat(r)
		r["acik"] = -1.0
	else:
		OturumAdaptor.kayit_zaman(r, ts)
	d["turn_open"] = false
	d["working"] = false
	d["waiting"] = false
	d["waiting_id"] = ""
	d["tur_bitti"] = tamamlandi
	d["terminal"] = tamamlandi
	if tamamlandi:
		d["aborted"] = false
	else:
		d["son_tur_kaynak"] = "bilinmiyor"
	d["lifecycle"] = true
	_etkinlik(d, ts, simdi)


func _girdi_bekle(d: Dictionary, p: Dictionary, ts: float, simdi: float, cagri := "") -> void:
	if not bool(d["turn_open"]):
		_turu_baslat(d, ts, simdi)
	var soru := _soru_metni(p)
	d["waiting"] = true
	d["waiting_id"] = cagri if cagri != "" else String(p.get("call_id", p.get("id", "")))
	d["soru"] = soru
	d["working"] = false
	d["tur_bitti"] = false
	d["lifecycle"] = true
	if soru != "":
		d["record"]["guncel"] = soru
	OturumAdaptor.kayit_zaman(d["record"], ts)
	_etkinlik(d, ts, simdi)


func _soru_metni(p: Dictionary) -> String:
	var parcalar: Array[String] = []
	var kaynak := p
	if not kaynak.has("questions") and p.get("arguments") is String:
		var argumanlar: Variant = JSON.parse_string(String(p["arguments"]))
		if argumanlar is Dictionary:
			kaynak = argumanlar
	var sorular: Variant = kaynak.get("questions", [])
	if sorular is Array:
		for s in sorular:
			if s is Dictionary:
				var metin := String(s.get("question", s.get("text", "")))
				if metin != "":
					parcalar.append(metin)
			elif s is String:
				parcalar.append(String(s))
	if parcalar.is_empty():
		for anahtar in ["prompt", "message", "question", "text"]:
			var metin := String(kaynak.get(anahtar, ""))
			if metin != "":
				parcalar.append(metin)
				break
	return Yazi.duz(" ".join(parcalar).strip_edges())


func _tur_baglanti(d: Dictionary, p: Dictionary) -> void:
	var model := String(p.get("model", ""))
	if model != "":
		d["model"] = model
	var pencere := OturumAdaptor.tamsayi(p.get("model_context_window", p.get("context_window", 0)))
	if pencere > 0:
		d["context_window"] = pencere


func _token_say(d: Dictionary, p: Dictionary) -> void:
	var bilgi: Dictionary = p.get("info", {}) if p.get("info") is Dictionary else p
	var toplam: Dictionary = bilgi.get("total_token_usage", {}) if bilgi.get("total_token_usage") is Dictionary else {}
	var son: Dictionary = bilgi.get("last_token_usage", {}) if bilgi.get("last_token_usage") is Dictionary else {}
	var kullanilan := son if not son.is_empty() else toplam
	var token := OturumAdaptor.tamsayi(kullanilan.get("input_tokens", 0)) + OturumAdaptor.tamsayi(kullanilan.get("cache_write_input_tokens", 0))
	if token <= 0:
		token = OturumAdaptor.tamsayi(kullanilan.get("cached_input_tokens", 0))
	if token > 0:
		d["context_tokens"] = token
	var pencere := OturumAdaptor.tamsayi(bilgi.get("model_context_window", 0))
	if pencere > 0:
		d["context_window"] = pencere


func _baslik_guncelle(d: Dictionary) -> void:
	if String(d["title"]) == "" and String(d["ilk_istek"]) != "":
		d["title"] = OturumAdaptor.kisalt(String(d["ilk_istek"]), 48)
	d["record"]["baslik"] = String(d["title"]) if String(d["title"]) != "" else String(d["native_id"])


func _benzersiz_durumlar() -> Array:
	var secilen := {}
	for yol in _dosya_onbellegi:
		var d: Dictionary = _dosya_onbellegi[yol]
		var kimlik := String(d["native_id"])
		if kimlik == "":
			continue
		var onceki: Dictionary = secilen.get(kimlik, {})
		if onceki.is_empty() or float(d["last_active"]) > float(onceki["last_active"]) or (float(d["last_active"]) == float(onceki["last_active"]) and String(d["path"]) > String(onceki["path"])):
			secilen[kimlik] = d
	var sonuc: Array = secilen.values()
	sonuc.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["native_id"]) < String(b["native_id"]))
	return sonuc


func _normalize_oturumlar(durumlar: Array, simdi: float) -> Array:
	var kimlikler := {}
	for d in durumlar:
		kimlikler[String(d["native_id"])] = d
	var kok_eslesme := {}
	for d in durumlar:
		if bool(d["is_child"]):
			kok_eslesme[String(d["native_id"])] = _ata_bul(d, kimlikler)
	var sonuc: Array = []
	for d in durumlar:
		if bool(d["is_child"]):
			continue
		var isciler: Array = []
		for child in durumlar:
			if bool(child["is_child"]) and kok_eslesme.get(String(child["native_id"]), "") == String(d["native_id"]):
				isciler.append(_isci_sozlugu(child, simdi))
		isciler.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var aa := 0 if String(a["state"]) == "working" else 1
			var bb := 0 if String(b["state"]) == "working" else 1
			if aa != bb:
				return aa < bb
			return float(a["last_active"]) > float(b["last_active"]))
		sonuc.append({
			"m": _mudur_sozlugu(d, isciler, simdi),
			"proje": String(d["cwd"]),
			"mt": _kok_mtime(d, kok_eslesme, durumlar),
			"ilk": OturumAdaptor.kisalt(String(d["ilk_istek"]), 400),
		})
	return sonuc


func _kok_mtime(kok: Dictionary, esleme: Dictionary, durumlar: Array) -> float:
	var mt := float(kok["mtime"])
	var kok_id := String(kok["native_id"])
	for d in durumlar:
		if bool(d["is_child"]) and String(esleme.get(String(d["native_id"]), "")) == kok_id:
			mt = maxf(mt, float(d["mtime"]))
	return mt


func _ata_bul(d: Dictionary, kimlikler: Dictionary) -> String:
	var simdi: Dictionary = d
	var gorulen := {}
	while true:
		var kimlik := String(simdi["native_id"])
		if gorulen.has(kimlik):
			return ""
		gorulen[kimlik] = true
		if not bool(simdi["is_child"]):
			return kimlik
		var parent := String(simdi["parent_id"])
		if parent == "" or not kimlikler.has(parent):
			return ""
		simdi = kimlikler[parent]
	return ""


func _mudur_sozlugu(d: Dictionary, isciler: Array, simdi: float) -> Dictionary:
	var baslik := String(d["title"])
	if baslik == "":
		baslik = String(d["native_id"])
	var m := OturumAdaptor.yeni_mudur(String(d["native_id"]), kod, String(d["cwd"]), baslik, simdi)
	var son_aktif := minf(float(d["last_active"]), simdi)
	m["last_active"] = son_aktif
	m["state"] = _mudur_durumu(d, isciler, simdi)
	if String(m["state"]) in ["idle", "away"] and not isciler.is_empty():
		var suzulmus_w: Array = []
		for w in isciler:
			var wyas := maxf(0.0, simdi - float(w.get("last_active", 0.0)))
			if String(w.get("state", "")) == "working":
				suzulmus_w.append(w)
			elif wyas <= 600.0 and float(w.get("last_active", 0.0)) >= son_aktif - 30.0:
				suzulmus_w.append(w)
		isciler = suzulmus_w
	else:
		var taze_w: Array = []
		for w in isciler:
			var wyas := maxf(0.0, simdi - float(w.get("last_active", 0.0)))
			if String(w.get("state", "")) == "working" or wyas <= Okuyucu.ISCI_PENCERESI:
				taze_w.append(w)
		isciler = taze_w
	m["last_text"] = String(d["last_text"])
	m["son_mesaj"] = String(d["son_mesaj"])
	m["guncel_is"] = _guncel_is(d, String(d["soru"]), baslik)
	m["soru"] = String(d["soru"])
	m["last_tool"] = String(d["last_tool"])
	m["active_skill"] = String(d.get("active_skill", ""))
	m["skills"] = (d.get("skills", []) as Array).duplicate()
	m["tur_bitti"] = bool(d["tur_bitti"])
	m["son_tur_kaynak"] = String(d.get("son_tur_kaynak", "insan"))
	m["workers"] = isciler
	m["_cwd"] = String(d["cwd"])
	m["_son_istek"] = String(d["son_istek"])
	m["durum_guveni"] = "kesin" if bool(d["lifecycle"]) else "tahmini"
	m["hedef"] = _hedef(String(d["native_id"]), String(d["cwd"]))
	m["context_window"] = int(d["context_window"])
	m["context_tokens"] = int(d["context_tokens"])
	m["baglam_token"] = int(d["context_tokens"])
	m["model"] = String(d["model"])
	m["started"] = float(d["started"]) if float(d["started"]) > 0.0 else son_aktif
	m["tool_count"] = int(d["tool_count"])
	return m


func _isci_sozlugu(d: Dictionary, simdi: float) -> Dictionary:
	var tip := _isci_tipi(d)
	var aciklama := String(d["agent_nickname"])
	if aciklama == "":
		aciklama = String(d["ilk_istek"])
	if aciklama == "":
		aciklama = String(d["agent_path"])
	var baslangic := float(d["started"]) if float(d["started"]) > 0.0 else float(d["last_active"])
	var w := OturumAdaptor.yeni_isci(String(d["native_id"]), kod, tip, OturumAdaptor.kisalt(aciklama, 120), baslangic)
	var son_aktif := minf(float(d["last_active"]), simdi)
	w["started"] = minf(baslangic, simdi)
	w["last_active"] = son_aktif
	w["state"] = _isci_durumu(d, simdi)
	w["tool_count"] = int(d["tool_count"])
	w["last_tool"] = String(d["last_tool"])
	w["active_skill"] = String(d.get("active_skill", ""))
	w["skills"] = (d.get("skills", []) as Array).duplicate()
	w["_cwd"] = String(d["cwd"])
	w["_son_istek"] = String(d["son_istek"])
	w["last_text"] = String(d["last_text"])
	w["son_mesaj"] = String(d["son_mesaj"])
	w["guncel_is"] = _guncel_is(d, String(d["soru"]), aciklama if aciklama != "" else String(d["native_id"]))
	w["tur_bitti"] = bool(d["terminal"])
	w["durum_guveni"] = "kesin" if bool(d["lifecycle"]) else "tahmini"
	w["agent_path"] = String(d["agent_path"])
	w["agent_nickname"] = String(d["agent_nickname"])
	w["context_window"] = int(d["context_window"])
	w["context_tokens"] = int(d["context_tokens"])
	w["hedef"] = _hedef(String(d["native_id"]), String(d["cwd"]))
	return w


func _isci_tipi(d: Dictionary) -> String:
	var yol := String(d["agent_path"]).replace("\\", "/").trim_suffix("/")
	if yol != "":
		var ad := yol.get_file().get_basename()
		for son in [".md", ".toml", ".yaml", ".yml"]:
			if ad.ends_with(son):
				ad = ad.trim_suffix(son)
		if ad != "":
			return ad
	var nick := String(d["agent_nickname"]).strip_edges()
	return nick if nick != "" else "codex"


func _guncel_is(d: Dictionary, soru: String, yedek: String) -> String:
	if soru != "":
		return OturumAdaptor.kisalt(soru, 160)
	if String(d["last_text"]) != "":
		return String(d["last_text"])
	if String(d["last_tool"]) != "":
		return "Son: " + String(d["last_tool"])
	return OturumAdaptor.kisalt(yedek, 160)


func _mudur_durumu(d: Dictionary, isciler: Array, simdi: float) -> String:
	var yas := maxf(0.0, simdi - float(d["last_active"]))
	var calisan_isci := false
	for w in isciler:
		if String(w["state"]) == "working":
			calisan_isci = true
	if bool(d["waiting"]) and yas < BEKLIYOR_PENCERESI:
		return "waiting"
	var arac_bekliyor := _arac_bekliyor(d, simdi, BEKLEYEN_ARAC_ESKI)
	if not bool(d["tur_bitti"]) and (yas < CALISIYOR_ESIK or arac_bekliyor):
		return "working"
	if calisan_isci:
		return "delegating"
	if yas >= MUDUR_UZAK:
		return "away"
	return "idle"


func _isci_durumu(d: Dictionary, simdi: float) -> String:
	if bool(d["terminal"]):
		return "done"
	var yas := maxf(0.0, simdi - float(d["last_active"]))
	if bool(d["waiting"]) and yas < BEKLIYOR_PENCERESI:
		return "working"
	if yas < ISCI_UYUKLUYOR or _arac_bekliyor(d, simdi, ISCI_ARAC_ESKI):
		return "working"
	return "stale"


func _arac_bekliyor(d: Dictionary, simdi: float, esik: float) -> bool:
	for cagri in d["pending_tools"]:
		var ts := float(d["pending_tool_ts"].get(cagri, 0.0))
		if ts > 0.0 and simdi - ts < esik:
			return true
	return false


func _hedef(native_id: String, cwd: String) -> Dictionary:
	if _masaustu_etkin and _komut_ayari == "" and OturumAdaptor.masaustu_uygulama_var(["ChatGPT.app", "Codex.app"]):
		var rx := RegEx.new()
		rx.compile("^[A-Za-z0-9_-]+$")
		if rx.search(native_id) != null:
			return {"acilabilir": true, "cevap_verilebilir": true, "strateji": "codex_desktop",
				"url": "codex://threads/" + native_id, "otomatik_yapistir": true}
	if komut != "":
		return OturumAdaptor.cli_hedef(kod, native_id, cwd, komut, ["resume", native_id, "--cd", cwd])
	return OturumAdaptor.cli_hedef(kod, native_id, cwd, "", ["resume", native_id, "--cd", cwd])


func _codex_uygulamasi_var(yol: String) -> bool:
	return DirAccess.dir_exists_absolute(yol) or DirAccess.dir_exists_absolute(PlatformYol.ev() + "/Applications/" + yol.get_file())


func _kayitlari_doldur(durumlar: Array) -> void:
	var kimlikler := {}
	var sirali: Array = []
	for d in durumlar:
		kimlikler[String(d["native_id"])] = d
		if not bool(d["is_child"]):
			sirali.append(d)
	for d in durumlar:
		if bool(d["is_child"]):
			sirali.append(d)
	for d in sirali:
		var r: Dictionary = d["record"]
		var ana := ""
		if bool(d["is_child"]):
			var kok_id := _ata_bul(d, kimlikler)
			if kok_id == "":
				continue
			r["t"] = "i"
			ana = kod + ":" + kok_id
		else:
			r["t"] = "m"
		r["ana"] = ana
		r["id"] = kod + ":" + String(d["native_id"])
		r["native_id"] = String(d["native_id"])
		r["provider"] = kod
		r["boyut"] = int(d["size"])
		r["ofset"] = int(d["offset"])
		r["baslik"] = String(d["title"]) if String(d["title"]) != "" else String(d["native_id"])
		r["son_istek"] = String(d["son_istek"])
		if String(d["soru"]) != "":
			r["guncel"] = String(d["soru"])
		elif String(d["last_text"]) != "":
			r["guncel"] = String(d["last_text"])
		else:
			r["guncel"] = String(d["last_tool"])
		r["cwd"] = String(d["cwd"])
		if String(d["cwd"]) != "":
			r["pdir"] = String(d["cwd"])
		if bool(d["is_child"]):
			r["agent"] = _isci_tipi(d)
			r["desc"] = String(d["agent_nickname"]) if String(d["agent_nickname"]) != "" else String(d["ilk_istek"])
			r["bitti"] = bool(d["terminal"])
		else:
			r["agent"] = ""
			r["desc"] = ""
			r["bitti"] = false
		# Şirket bu adaptörün işi değil; kayit_yeni boş bırakır.
		_kayitlar[kod + ":" + String(d["native_id"])] = r
