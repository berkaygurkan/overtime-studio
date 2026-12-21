class_name AntigravityAdaptor
extends OturumAdaptor
## Antigravity CLI metadata önbelleğini salt okunur oturumlara çevirir.
## Metadata yalnız özet içerir: durum ve Puantaj zamanı açıkça tahmindir.

const CALISMA_PENCERE_SN := 120.0

var kod := "antigravity"
var metadata_yolu := ""

var _komut_yolu := ""
var _komut_ayari := ""
var _masaustu_etkin := true
var _metadata_mt := -1.0
var _metadata_imza := 0
var _son_hata_ms := 0
var _parse_sayisi := 0
var _yukle_hatasi := ""
var _ozetler: Array = []
var _cli_ozetler: Array = []
var _db_ozetler: Array = []
var _tr_onbellek: Dictionary = {}
var _brain_yolu := ""
var _app_db_yolu := ""


func _init(ayar: Dictionary = {}) -> void:
	etkin = bool(ayar.get("etkin", true))
	var by := String(ayar.get("brain", OS.get_environment("OFIS_ANTIGRAVITY_BRAIN"))).strip_edges().replace("\\", "/")
	if by.begins_with("~/"):
		by = PlatformYol.ev() + by.substr(1)
	if by == "" and OS.get_environment("OFIS_ANTIGRAVITY_TRANSCRIPT") != "0" and PlatformYol.ev() != "":
		by = PlatformYol.ev() + "/.gemini/antigravity/brain"
	_brain_yolu = by.trim_suffix("/")
	var ayar_yolu := String(ayar.get("metadata", "")).strip_edges()
	var env_yolu := OS.get_environment("OFIS_ANTIGRAVITY_METADATA").strip_edges()
	if ayar_yolu == "":
		metadata_yolu = PlatformYol.antigravity_metadata()
		if env_yolu == "" and PlatformYol.ev() != "":
			var app_db := PlatformYol.ev() + "/.gemini/antigravity/conversation_summaries.db"
			if FileAccess.file_exists(app_db):
				_app_db_yolu = app_db
				if not FileAccess.file_exists(metadata_yolu):
					metadata_yolu = app_db
	else:
		metadata_yolu = _ev_yolu(ayar_yolu).replace("\\", "/")
	_komut_ayari = String(ayar.get("komut", "")).strip_edges()
	_masaustu_etkin = bool(ayar.get("masaustu_etkin", true)) and OS.get_environment("OFIS_TEST") != "1"
	var komut := _komut_ayari
	if komut == "":
		komut = "agy"
	komut = _ev_yolu(komut)
	var adaylar := []
	if PlatformYol.ev() != "":
		adaylar.append(PlatformYol.ev() + "/.local/bin/agy")
	_komut_yolu = OturumAdaptor.komut_coz(komut, adaylar)


func tara(simdi: float = -1.0) -> Array:
	if not etkin:
		_kayitlar.clear()
		return []
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	hata = ""
	var meta_var := metadata_yolu != "" and FileAccess.file_exists(metadata_yolu)
	var db_var := _app_db_yolu != "" and FileAccess.file_exists(_app_db_yolu)
	if not meta_var and not db_var:
		_metadata_mt = -1.0
		# Dosya geçici olarak kaybolursa son iyi özetleri/Puantaj kayıtlarını koru.
		return []
	var db_ozetler: Array = []
	var cli_ozetler: Array = []
	if _app_db_mi():
		if _app_db_yukle(metadata_yolu):
			db_ozetler = _db_ozetler.duplicate()
		else:
			db_ozetler = _db_ozetler.duplicate()
		hata = _yukle_hatasi
	else:
		if meta_var:
			var bayt := FileAccess.get_file_as_bytes(metadata_yolu)
			var mt := float(FileAccess.get_modified_time(metadata_yolu))
			var imza := _bayt_hash(bayt)
			var simdi_ms := Time.get_ticks_msec()
			if imza != _metadata_imza or (_yukle_hatasi != "" and simdi_ms - _son_hata_ms > 5000):
				_metadata_yukle(bayt, mt, imza)
			hata = _yukle_hatasi
			cli_ozetler = _cli_ozetler.duplicate()
		if db_var and _app_db_yolu != metadata_yolu:
			_app_db_yukle(_app_db_yolu)
			if hata == "" and _yukle_hatasi != "":
				hata = _yukle_hatasi
			db_ozetler = _db_ozetler.duplicate()
	if not db_ozetler.is_empty() or not cli_ozetler.is_empty():
		var birlesik: Dictionary = {}
		for o in cli_ozetler:
			birlesik[String(o["id"])] = o
		for o in db_ozetler:
			var k := String(o["id"])
			if not birlesik.has(k) or float(o["updated_at"]) >= float(birlesik[k]["updated_at"]):
				birlesik[k] = o
		_ozetler = birlesik.values()
	elif _yukle_hatasi == "":
		_ozetler.clear()
	_kayitlar.clear()
	var oturumlar: Array = []
	var tr_map: Dictionary = {}
	var alt_kimlikler: Dictionary = {}
	for ozet in _ozetler:
		var guncelleme0 := float(ozet["updated_at"])
		if simdi - guncelleme0 > Okuyucu.KAT_PENCERESI:
			continue
		var nid := String(ozet["id"])
		var tr0 := _transcript_ozeti(nid, simdi)
		if not tr0.is_empty():
			tr_map[nid] = tr0
			for sw in tr0.get("workers", []):
				alt_kimlikler[String(sw.get("native_id", ""))] = true
	for ozet in _ozetler:
		var guncelleme := float(ozet["updated_at"])
		if simdi - guncelleme > GUNLUK_PENCERE:
			continue
		var native_id := String(ozet["id"])
		if alt_kimlikler.has(native_id):
			continue
		var cwd := String(ozet["cwd"])
		var baslik := String(ozet["title"])
		var ilk_istek := OturumAdaptor.kisalt(String(ozet["preview"]), 400)
		var m := yeni_mudur(native_id, kod, cwd, baslik, guncelleme)
		var has_status := String(ozet.get("status", "")) != ""
		var calisiyor := bool(ozet.get("aktif", false)) if has_status else (absf(simdi - guncelleme) <= CALISMA_PENCERE_SN)
		m["state"] = "working" if calisiyor else "idle"
		m["last_active"] = guncelleme
		m["guncel_is"] = baslik
		m["tur_bitti"] = m["state"] != "working"
		m["son_tur_kaynak"] = "bilinmiyor"   # metadata gerçek tur bitişi kanıtı değildir
		m["durum_guveni"] = "kesin" if has_status else "tahmini"
		m["destek"] = "temel"
		var tr: Dictionary = tr_map.get(native_id, {})
		if not tr.is_empty():
			m["destek"] = "tam"
			m["durum_guveni"] = "kesin"
			if float(tr.get("son_ts", 0.0)) > float(m["last_active"]):
				m["last_active"] = minf(float(tr["son_ts"]), simdi)
			if not has_status and absf(simdi - float(m["last_active"])) <= CALISMA_PENCERE_SN:
				m["state"] = "working"
				m["tur_bitti"] = false
			if int(tr.get("tool_count", 0)) > 0:
				m["tool_count"] = int(tr["tool_count"])
			if String(tr.get("last_tool", "")) != "":
				m["last_tool"] = String(tr["last_tool"])
			if String(tr.get("model", "")) != "":
				m["model"] = String(tr["model"])
			if int(tr.get("context_tokens", 0)) > 0:
				m["context_tokens"] = int(tr["context_tokens"])
				m["baglam_token"] = int(tr["context_tokens"])
			m["active_skill"] = String(tr.get("active_skill", ""))
			m["skills"] = (tr.get("skills", []) as Array).duplicate()
			var ws: Array = (tr.get("workers", []) as Array).duplicate(true)
			m["workers"] = ws
			var calisan_isci := false
			for w in ws:
				if String(w.get("state", "")) == "working":
					calisan_isci = true
			if calisan_isci and String(m["state"]) == "idle":
				m["state"] = "delegating"
				m["tur_bitti"] = false
			elif calisan_isci and String(m["state"]) == "working" and bool(tr.get("bekliyor_alt", false)):
				m["state"] = "delegating"
		if has_status and String(m["state"]) == "idle" and absf(simdi - float(m["last_active"])) >= OturumAdaptor.MUDUR_UZAK:
			m["state"] = "away"
		if String(m["state"]) in ["idle", "away"] and not (m["workers"] as Array).is_empty():
			var kalan_w: Array = []
			for w in m["workers"]:
				var wyas := maxf(0.0, simdi - float(w.get("last_active", 0.0)))
				if String(w.get("state", "")) == "working" or wyas <= 600.0:
					kalan_w.append(w)
			m["workers"] = kalan_w
		var args := ["--conversation", native_id]
		var proje_id := String(ozet.get("project_id", ""))
		if proje_id != "":
			args.append_array(["--project", proje_id])
		if _masaustu_etkin and _komut_ayari == "" and OturumAdaptor.masaustu_uygulama_var(["Antigravity.app"]):
			m["hedef"] = {"acilabilir": true, "cevap_verilebilir": true, "strateji": "antigravity_desktop",
				"url": "antigravity://", "cwd": cwd, "native_id": native_id, "otomatik_yapistir": true}
		else:
			m["hedef"] = cli_hedef(kod, native_id, cwd, _komut_yolu, args)
		oturumlar.append({"m": m, "proje": cwd, "mt": guncelleme, "ilk": ilk_istek})
		_kayitlar["antigravity:" + native_id] = _kayit_olustur(native_id, cwd, baslik, ilk_istek, guncelleme)
	oturumlar.sort_custom(func(a, b): return float(a["m"]["last_active"]) > float(b["m"]["last_active"]))
	return oturumlar


func kapat() -> void:
	_ozetler.clear()
	_cli_ozetler.clear()
	_db_ozetler.clear()
	_kayitlar.clear()
	_tr_onbellek.clear()
	_metadata_imza = 0
	_son_hata_ms = 0


static func _strip_arg(v) -> String:
	var s := String(v).strip_edges()
	while s.length() >= 2 and s.begins_with("\"") and s.ends_with("\""):
		s = s.substr(1, s.length() - 2).strip_edges()
	return s


static func _model_kisa(m: String) -> String:
	var k := m.to_lower()
	for p in ["gemini", "opus", "sonnet", "haiku", "claude", "gpt"]:
		if k.find(p) >= 0:
			return p
	return ""


func _transcript_ham_ozet(conv_id: String, alt_icin: bool) -> Dictionary:
	if _brain_yolu == "" or conv_id == "":
		return {}
	var yol := "%s/%s/.system_generated/logs/transcript.jsonl" % [_brain_yolu, conv_id]
	if not FileAccess.file_exists(yol):
		return {}
	var mt := float(FileAccess.get_modified_time(yol))
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return {}
	var boyut := int(f.get_length())
	var ob = _tr_onbellek.get(yol)
	if ob != null and float(ob["mtime"]) == mt and int(ob["size"]) == boyut:
		f.close()
		return ob["veri"]
	var oku_bayt := mini(boyut, Okuyucu.KUYRUK_BAYT)
	if boyut > oku_bayt:
		f.seek(boyut - oku_bayt)
	var buf := f.get_buffer(oku_bayt)
	f.close()
	var metin := buf.get_string_from_utf8()
	var satirlar := metin.split("\n", false)
	var bas_i := 1 if boyut > oku_bayt else 0
	var ilk_ts := 0.0
	var son_ts := 0.0
	var son_tip := ""
	var model := ""
	var ctx := 0
	var tool_count := 0
	var last_tool := ""
	var skill_bag: Dictionary = {"active_skill": "", "skills": []}
	var bekleyen_spawn: Array = []
	var altlar: Dictionary = {}
	var alt_sira: Array = []
	var idrx := RegEx.new()
	idrx.compile("\"conversationId\"\\s*:\\s*\"([A-Za-z0-9_-]+)\"")
	var sndrx := RegEx.new()
	sndrx.compile("sender=([A-Za-z0-9_-]+)")
	for i in range(bas_i, satirlar.size()):
		var satir: String = satirlar[i]
		if not satir.begins_with("{"):
			continue
		var r = JSON.parse_string(satir)
		if not (r is Dictionary):
			continue
		var ts := OturumAdaptor.zaman(String(r.get("created_at", "")))
		if ts > 0.0:
			if ilk_ts <= 0.0:
				ilk_ts = ts
			son_ts = maxf(son_ts, ts)
		var tip := String(r.get("type", ""))
		son_tip = tip
		if tip == "PLANNER_RESPONSE":
			var md := String(r.get("model", ""))
			if md != "":
				model = _model_kisa(md)
			var tok := int(r.get("input_tokens", 0)) + int(r.get("cache_read_tokens", 0))
			if tok > 0:
				ctx = tok
			var calls = r.get("tool_calls", [])
			if calls is Array:
				for tc in calls:
					if not (tc is Dictionary):
						continue
					var tn := String(tc.get("name", ""))
					if tn == "":
						continue
					var norm := OturumAdaptor.arac_norm(tn)
					tool_count += 1
					last_tool = norm
					var args = tc.get("args", {})
					if not (args is Dictionary):
						continue
					if tn in ["read_file", "view_file"]:
						var sk := OturumAdaptor.skill_yoldan(_strip_arg(args.get("Path", args.get("AbsolutePath", ""))))
						if sk != "":
							OturumAdaptor.skill_ekle(skill_bag, sk)
					elif not alt_icin and tn == "invoke_subagent":
						bekleyen_spawn.append({
							"role": _strip_arg(args.get("Role", "Worker")),
							"type_name": _strip_arg(args.get("TypeName", "worker")),
							"prompt": OturumAdaptor.kisalt(_strip_arg(args.get("Prompt", "")), 120),
							"ts": ts,
						})
					elif not alt_icin and tn == "send_message":
						var rec := _strip_arg(args.get("Recipient", ""))
						if rec != "" and altlar.has(rec):
							var sd: Dictionary = altlar[rec]
							sd["replied"] = false
							sd["req_ts"] = maxf(float(sd.get("req_ts", 0.0)), ts)
		elif not alt_icin and tip == "GENERIC":
			var c_str := String(r.get("content", ""))
			if c_str.find("Created the following subagent") >= 0:
				var m1 := idrx.search(c_str)
				if m1 != null:
					var sid := m1.get_string(1)
					var spec: Dictionary = bekleyen_spawn.pop_front() if not bekleyen_spawn.is_empty() else {"role": "Worker", "type_name": "worker", "prompt": "", "ts": ts}
					if not altlar.has(sid):
						alt_sira.append(sid)
					altlar[sid] = {
						"id": sid,
						"role": String(spec["role"]),
						"type_name": String(spec["type_name"]),
						"prompt": String(spec["prompt"]),
						"started": float(spec["ts"]) if float(spec["ts"]) > 0.0 else ts,
						"req_ts": ts,
						"reply_ts": 0.0,
						"replied": false,
					}
		elif not alt_icin and tip == "SYSTEM_MESSAGE":
			var s_str := String(r.get("content", ""))
			if s_str.find("sender=") >= 0:
				var m2 := sndrx.search(s_str)
				if m2 != null:
					var snd := m2.get_string(1)
					if altlar.has(snd):
						var sd2: Dictionary = altlar[snd]
						if ts >= float(sd2.get("req_ts", 0.0)):
							sd2["replied"] = true
							sd2["reply_ts"] = maxf(float(sd2.get("reply_ts", 0.0)), ts)
	var out := {
		"ilk_ts": ilk_ts, "son_ts": son_ts, "mt": mt, "son_tip": son_tip,
		"model": model, "context_tokens": ctx, "tool_count": tool_count, "last_tool": last_tool,
		"active_skill": String(skill_bag["active_skill"]), "skills": skill_bag["skills"],
		"altlar": altlar, "alt_sira": alt_sira,
	}
	_tr_onbellek[yol] = {"mtime": mt, "size": boyut, "veri": out}
	return out


func _transcript_ozeti(conv_id: String, simdi: float) -> Dictionary:
	var ana := _transcript_ham_ozet(conv_id, false)
	if ana.is_empty():
		return {}
	var altlar: Dictionary = ana.get("altlar", {})
	var workers: Array = []
	for sid in ana.get("alt_sira", []):
		var sp: Dictionary = altlar.get(sid, {})
		if sp.is_empty():
			continue
		var sub := _transcript_ham_ozet(String(sid), true)
		var sub_ts := float(sub.get("son_ts", 0.0)) if not sub.is_empty() else 0.0
		var rep_ts := float(sp.get("reply_ts", 0.0))
		var la := maxf(float(sp.get("started", 0.0)), maxf(sub_ts, rep_ts))
		if la <= 0.0:
			la = float(ana.get("son_ts", simdi))
		var yas := maxf(0.0, simdi - la)
		var replied := bool(sp.get("replied", false))
		if replied and yas > 600.0:
			continue
		if not replied and yas > Okuyucu.ISCI_PENCERESI:
			continue
		var st := "done" if replied else ("working" if yas <= Okuyucu.ISCI_UYUKLUYOR else "stale")
		var wtip := String(sp.get("type_name", ""))
		var desc := String(sp.get("role", ""))
		if desc == "" or desc == wtip:
			desc = String(sp.get("prompt", ""))
		var started := float(sub.get("ilk_ts", 0.0)) if float(sub.get("ilk_ts", 0.0)) > 0.0 else float(sp.get("started", la))
		var w := OturumAdaptor.yeni_isci(String(sid), kod, wtip if wtip != "" else "worker", desc, minf(started, simdi))
		w["last_active"] = minf(la, simdi)
		w["state"] = st
		w["durum_guveni"] = "kesin"
		if not sub.is_empty():
			w["tool_count"] = int(sub.get("tool_count", 0))
			w["last_tool"] = String(sub.get("last_tool", ""))
			w["model"] = String(sub.get("model", ""))
			w["active_skill"] = String(sub.get("active_skill", ""))
			w["skills"] = (sub.get("skills", []) as Array).duplicate()
		workers.append(w)
	workers.sort_custom(func(a, b):
		var ca := 0 if String(a["state"]) == "working" else 1
		var cb := 0 if String(b["state"]) == "working" else 1
		if ca != cb:
			return ca < cb
		return float(a["last_active"]) > float(b["last_active"])
	)
	workers = workers.slice(0, Okuyucu.MAX_ISCI)
	var bek_alt := false
	for w in workers:
		if String(w["state"]) == "working":
			bek_alt = true
	return {
		"son_ts": float(ana.get("son_ts", 0.0)),
		"model": String(ana.get("model", "")),
		"context_tokens": int(ana.get("context_tokens", 0)),
		"tool_count": int(ana.get("tool_count", 0)),
		"last_tool": String(ana.get("last_tool", "")),
		"active_skill": String(ana.get("active_skill", "")),
		"skills": (ana.get("skills", []) as Array).duplicate(),
		"workers": workers,
		"bekliyor_alt": bek_alt,
	}


func _bayt_hash(bayt: PackedByteArray) -> int:
	var h := 5381
	for i in bayt.size():
		h = ((h << 5) + h + bayt[i]) & 0x7fffffff
	return h


func _app_db_mi() -> bool:
	return metadata_yolu.to_lower().ends_with(".db")


static func _sqlite_immutable_uri(yol: String) -> String:
	var enc := yol.replace("%", "%25").replace(" ", "%20").replace("?", "%3F").replace("#", "%23")
	return "file:" + enc + "?immutable=1"


static func _dosya_kopyala_ikili(kaynak: String, hedef: String) -> bool:
	if not FileAccess.file_exists(kaynak):
		return false
	var bayt := FileAccess.get_file_as_bytes(kaynak)
	var f := FileAccess.open(hedef, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bayt)
	f.close()
	return true


static func _json_satirlari(output: Array):
	var txt := "".join(output).strip_edges()
	if txt == "":
		return []
	return JSON.parse_string(txt)


func _kopya_db_sorgula(sqlite3: String, hedef_yol: String, sql: String) -> Variant:
	var tmp_dir := PlatformYol.gecici()
	if tmp_dir == "":
		return null
	var temel := "%s/overtime_agy_%d.db" % [tmp_dir.trim_suffix("/"), OS.get_process_id()]
	var dosyalar := [temel, temel + "-wal", temel + "-shm"]
	for d in dosyalar:
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(d)
	if not _dosya_kopyala_ikili(hedef_yol, temel):
		return null
	_dosya_kopyala_ikili(hedef_yol + "-wal", temel + "-wal")
	_dosya_kopyala_ikili(hedef_yol + "-shm", temel + "-shm")
	var output: Array = []
	var args := PackedStringArray([temel, ".timeout 1500", ".mode json", sql])
	var kod := OS.execute(sqlite3, args, output)
	for d in dosyalar:
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(d)
	if kod != 0:
		return null
	var data: Variant = _json_satirlari(output)
	return data if (data is Array) else null


func _app_db_yukle(yol := "") -> bool:
	var hedef_yol := yol if yol != "" else metadata_yolu
	_yukle_hatasi = ""
	var sqlite3 := ""
	if OS.get_name() == "macOS":
		sqlite3 = OturumAdaptor.komut_coz("sqlite3", ["/usr/bin/sqlite3"])
	else:
		sqlite3 = OturumAdaptor.komut_coz("sqlite3", [])
	if sqlite3 == "":
		_yukle_hatasi = "sqlite3 bulunamadı"   # dil: yok (iç hata)
		return false
	var sql := "SELECT conversation_id,title,preview,last_modified_time,workspace_uris,status,project_id,not_fully_idle,killed FROM conversation_summaries"
	var data: Variant = null
	var wal_yol := hedef_yol + "-wal"
	var wal_var := FileAccess.file_exists(wal_yol)
	var wal_bos := not wal_var
	if wal_var:
		var wf := FileAccess.open(wal_yol, FileAccess.READ)
		if wf != null:
			wal_bos = (wf.get_length() == 0)
			wf.close()
	# WAL yok/boşsa immutable=1 URI -shm yaratmaya çalışmadan (SQLITE_CANTOPEN 14 olmadan) salt okunur okur.
	if wal_bos:
		var out_imm: Array = []
		if OS.execute(sqlite3, PackedStringArray([_sqlite_immutable_uri(hedef_yol), ".mode json", sql]), out_imm) == 0:
			var parsed_imm: Variant = _json_satirlari(out_imm)
			if parsed_imm is Array:
				data = parsed_imm
	if data == null:
		var output: Array = []
		var args := PackedStringArray(["-readonly", hedef_yol, ".timeout 1500", ".mode json", sql])
		if OS.execute(sqlite3, args, output) == 0:
			var parsed_ro: Variant = _json_satirlari(output)
			if parsed_ro is Array:
				data = parsed_ro
	# WAL checkpoint/eksik -shm nedeniyle -readonly başarısız olursa geçici salt kopyadan oku; kaynak DB'ye asla yazma.
	if data == null:
		data = _kopya_db_sorgula(sqlite3, hedef_yol, sql)
	if not (data is Array):
		_yukle_hatasi = "Antigravity DB okunamadı"   # dil: yok (iç hata)
		return false
	var yeni_ozetler: Array = []
	for row in data:
		if not (row is Dictionary):
			continue
		if _sayi(row.get("killed", 0)) != 0:
			continue
		var native_id := String(row.get("conversation_id", "")).strip_edges()
		if native_id == "":
			continue
		var uri_deger: Variant = []
		var workspace_raw := String(row.get("workspace_uris", "[]"))
		if workspace_raw != "":
			var parsed: Variant = JSON.parse_string(workspace_raw)
			if parsed is Array:
				uri_deger = parsed
		var cwd := _workspace_yolu(uri_deger)
		if cwd == "":
			continue
		var guncelleme := OturumAdaptor.zaman(String(row.get("last_modified_time", "")))
		if guncelleme <= 0.0:
			continue
		var baslik := String(row.get("title", "")).strip_edges()
		if baslik == "":
			baslik = native_id
		var status := String(row.get("status", "")).to_lower()
		if status.contains("deleted") or status.contains("archived"):
			continue
		var aktif := _sayi(row.get("not_fully_idle", 0)) != 0 or status.contains("running") or status.contains("active")
		yeni_ozetler.append({
			"id": native_id,
			"title": baslik,
			"preview": String(row.get("preview", "")),
			"updated_at": guncelleme,
			"cwd": cwd,
			"project_id": String(row.get("project_id", "")).strip_edges(),
			"aktif": aktif,
			"status": status,
		})
	_db_ozetler = yeni_ozetler
	return true


func _sayi(v) -> int:
	if v is int:
		return int(v)
	if v is float:
		return int(v)
	var s := String(v).to_lower()
	return 1 if s in ["1", "true"] else 0


func _metadata_yukle(bayt: PackedByteArray, mt: float, imza: int) -> void:
	_metadata_mt = mt
	_metadata_imza = imza
	_yukle_hatasi = ""
	_parse_sayisi += 1
	var yeni_ozetler: Array = []
	var json := JSON.new()
	if json.parse(bayt.get_string_from_utf8()) != OK or not (json.data is Dictionary):
		_yukle_hatasi = "geçersiz metadata JSON"   # dil: yok (iç hata)
		_son_hata_ms = Time.get_ticks_msec()
		return
	var konusmalar = json.data.get("conversations", {})
	if not (konusmalar is Dictionary):
		_yukle_hatasi = "metadata conversations alanı geçersiz"   # dil: yok (iç hata)
		_son_hata_ms = Time.get_ticks_msec()
		return
	for id_anahtari in konusmalar:
		var kayit = konusmalar[id_anahtari]
		if not (kayit is Dictionary):
			continue
		var summary = kayit.get("summary", {})
		if not (summary is Dictionary) or summary.is_empty():
			continue
		if _internal_mi(summary.get("Internal", false)) or _internal_mi(summary.get("Archived", false)) or _internal_mi(summary.get("Deleted", false)):
			continue
		var native_id := String(summary.get("ID", id_anahtari)).strip_edges()
		if native_id == "":
			native_id = String(id_anahtari).strip_edges()
		if native_id == "":
			continue
		var cwd := _workspace_yolu(summary.get("WorkspaceURIs", []))
		if cwd == "":
			continue
		var guncelleme := OturumAdaptor.zaman(summary.get("UpdatedAt", ""))
		if guncelleme <= 0.0:
			continue
		var baslik := String(summary.get("Title", "")).strip_edges()
		if baslik == "":
			baslik = native_id
		yeni_ozetler.append({
			"id": native_id,
			"title": baslik,
			"preview": String(summary.get("Preview", "")),
			"updated_at": guncelleme,
			"cwd": cwd,
			"project_id": String(summary.get("ProjectID", "")).strip_edges(),
		})
	_cli_ozetler = yeni_ozetler
	_son_hata_ms = 0


func _kayit_olustur(native_id: String, cwd: String, baslik: String, ilk_istek: String, ts: float) -> Dictionary:
	var r := kayit_yeni("m", cwd, 600.0)
	r["native_id"] = native_id
	r["baslik"] = baslik
	r["ilk_istek"] = ilk_istek
	r["guncel"] = baslik
	r["cwd"] = cwd
	# UpdatedAt tek bir çıkarım etkinlik işaretidir; süre veya kullanıcı turu uydurulmaz.
	kayit_zaman(r, ts)
	r["kaynak"] = "antigravity_metadata_updated_at"
	r["tahmini"] = true
	return r


func _workspace_yolu(deger) -> String:
	if not (deger is Array):
		return ""
	for uri in deger:
		var yol := _dosya_uri_yolu(String(uri))
		if yol != "":
			return yol
	return ""


## Yalnız yerel file:// URI'lerini kabul eder; yüzde kodlarını çözer,
## uzak makine/şema ve ../ gezintisini reddeder.
func _dosya_uri_yolu(uri: String) -> String:
	var s := uri.strip_edges()
	if not s.to_lower().begins_with("file://"):
		return ""
	var govde := s.substr(7)
	for ayrac in ["?", "#"]:
		var i := govde.find(ayrac)
		if i >= 0:
			govde = govde.substr(0, i)
	var yol := ""
	var mutlak := false
	if govde.begins_with("/"):
		yol = govde
		mutlak = true
	elif govde.to_lower().begins_with("localhost/"):
		yol = govde.substr(9)
		mutlak = true
	elif _surucu_mu(govde):
		yol = govde
		mutlak = true
	else:
		return ""
	yol = yol.uri_decode()
	for bayt in yol.to_utf8_buffer():
		if bayt < 32:
			return ""
	var parcalar := PackedStringArray()
	for parca in yol.split("/", false):
		if parca == "" or parca == ".":
			continue
		if parca == "..":
			return ""
		parcalar.append(parca)
	if parcalar.is_empty():
		return "/" if mutlak else ""
	if _surucu_parcasi_mi(parcalar[0]):
		return parcalar[0] + "/" + "/".join(parcalar.slice(1))
	if not mutlak:
		return ""
	return "/" + "/".join(parcalar)


func _surucu_parcasi_mi(parca: String) -> bool:
	if parca.length() != 2 or parca[1] != ":":
		return false
	var harf := parca[0].to_lower()
	return harf >= "a" and harf <= "z"


func _surucu_mu(yol: String) -> bool:
	if yol.length() < 3 or yol[1] != ":" or yol[2] != "/":
		return false
	return _surucu_parcasi_mi(yol.substr(0, 2))


func _internal_mi(deger) -> bool:
	if deger is bool:
		return bool(deger)
	return String(deger).to_lower() == "true"


func _ev_yolu(yol: String) -> String:
	if yol.begins_with("~/"):
		return PlatformYol.ev() + yol.substr(1)
	return yol
