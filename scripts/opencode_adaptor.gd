class_name OpenCodeAdaptor
extends OturumAdaptor
## OpenCode'ın V2 SQLite deposunu salt okunur tarar. Eski JSONL/V1 düzenleri
## bilinçli olarak reddedilir; yalnız doğrulanmış V2 alanları normalize edilir.

var kod := "opencode"
var db_yol := ""
var komut_ayari := ""
var komut := ""
var salt_okunur := false
const TARAMA_ARALIK := 0.5

var _onbellek: Dictionary = {}          ## native_id -> {imza, ozet}
var _sonuc: Array = []
var _son_kontrol := 0.0
var _test_modu := false
var _masaustu_etkin := true
var _db = null
var _cli_sqlite := ""
var _db_modu := ""
var _db_dosya := ""
var _arsiv_filtresi := ""
var _v2_ok_yol := ""
var _db_imza := ""
var _son_oturumlar: Dictionary = {}
var _son_sira: Array[String] = []
var _son_imzalar: Dictionary = {}


const OTURUM_SUTUNLARI := """s.id, s.parent_id, s.directory, s.title, s.agent, s.model,
	s.time_created, s.time_updated, s.time_idle, s.idle_outcome, s.time_busy,
	s.tokens_input, s.tokens_output, s.tokens_reasoning, s.tokens_cache_read, s.tokens_cache_write"""

const MESAJ_SUTUNLARI := """m.id, m.session_id, m.type, m.seq, m.time_created, m.time_updated,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.text') END AS text,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.outcome') END AS outcome,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.time.completed') END AS completed,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.model.id') END AS model_id,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.tokens.input') END AS token_input,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.tokens.output') END AS token_output,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.tokens.reasoning') END AS token_reasoning,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.tokens.cache.read') END AS token_cache_read,
	CASE WHEN json_valid(m.data) THEN json_extract(m.data, '$.tokens.cache.write') END AS token_cache_write,
	CASE WHEN json_valid(m.data) THEN (
		SELECT group_concat(CASE WHEN json_extract(j.value, '$.type') = 'text' THEN json_extract(j.value, '$.text') END, char(10))
		FROM json_each(m.data, '$.content') j
	) END AS content_text"""

const PARCA_SUTUNLARI := """p.message_id, p.session_id, p.ordinal, p.type, p.call_id, p.time_created, p.time_updated,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.text') END AS text,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.name') END AS tool_name,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.id') END AS tool_id,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.state.status') END AS tool_state,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.time.created') END AS tool_created,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.time.completed') END AS tool_completed,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.state.metadata.kind') END AS approval_kind,
	CASE WHEN json_valid(p.data) THEN COALESCE(json_extract(p.data, '$.state.input.id'), json_extract(p.data, '$.state.input.name'), '') END AS skill_id,
	CASE WHEN json_valid(p.data) THEN COALESCE(json_extract(p.data, '$.state.input.filePath'), json_extract(p.data, '$.state.input.path'), '') END AS file_path,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.state.input.questions[0].question') END AS question,
	CASE WHEN json_valid(p.data) THEN json_extract(p.data, '$.state.input.questions[0].header') END AS question_header"""


func _init(ayar: Dictionary = {}) -> void:
	if not (ayar is Dictionary):
		ayar = {}
	etkin = bool(ayar.get("etkin", true))
	_test_modu = OS.get_environment("OFIS_TEST") == "1"
	_masaustu_etkin = bool(ayar.get("masaustu_etkin", true)) and not _test_modu
	db_yol = _metin(ayar.get("db", ayar.get("db_path", ayar.get("db_yol", "")))).strip_edges().replace("\\", "/")
	if db_yol.begins_with("~/"):
		db_yol = PlatformYol.ev() + db_yol.substr(1)
	if db_yol == "":
		db_yol = PlatformYol.opencode_db()
	komut_ayari = _metin(ayar.get("komut", ayar.get("command", ""))).strip_edges()
	if komut_ayari.begins_with("~/"):
		komut_ayari = PlatformYol.ev() + komut_ayari.substr(1)
	# Belirtilen komut override'dır; boşsa PATH ve macOS uygulama paketi denenir.
	if komut_ayari != "":
		komut = komut_coz(komut_ayari)
	else:
		komut = komut_coz("opencode", ["/Applications/OpenCode.app/Contents/Resources/opencode-cli"])


func tara(simdi: float = -1.0) -> Array:
	hata = ""
	if not etkin:
		_kayitlar.clear()
		_onbellek.clear()
		_sonuc.clear()
		_son_oturumlar.clear()
		_son_sira.clear()
		_son_imzalar.clear()
		_db_imza = ""
		_v2_ok_yol = ""
		_son_kontrol = 0.0
		return []
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	var gercek_simdi := float(Time.get_unix_time_from_system())
	if not _test_modu and _son_kontrol > 0.0 and gercek_simdi - _son_kontrol < TARAMA_ARALIK:
		return _sonuc.duplicate(true)
	_son_kontrol = gercek_simdi
	var ham_dosya := _mutlak(db_yol)
	if ham_dosya != "" and FileAccess.file_exists(ham_dosya) and _taranmis and not _test_modu:
		var dosya_imza := _dosya_durum_imzasi(ham_dosya)
		if dosya_imza != "" and dosya_imza == _db_imza and _v2_ok_yol == ham_dosya:
			return _yenile_bellekten(simdi)
	if not _baglan():
		return _gecici_hata_yedegi(ham_dosya, simdi)
	if not _v2_semasi_var():
		_db_kapat()
		return _gecici_hata_yedegi(ham_dosya, simdi)

	var sinir_ms := int((simdi - GUNLUK_PENCERE) * 1000.0)
	var satirlar: Variant = _sorgu("SELECT " + OTURUM_SUTUNLARI + " FROM session_v2 s WHERE " + _arsiv_filtresi + "(s.time_updated >= ? OR s.time_created >= ?) ORDER BY s.time_updated DESC, s.id", [sinir_ms, sinir_ms])
	if satirlar == null:
		_db_kapat()
		return _gecici_hata_yedegi(ham_dosya, simdi)
	var oturumlar: Dictionary = {}
	var sira: Array[String] = []
	for satir in satirlar:
		var o: Dictionary = satir
		var id := String(o.get("id", ""))
		if id != "" and not oturumlar.has(id):
			oturumlar[id] = o
			sira.append(id)
	# Yeni bir işçinin ana oturumu 30 günün dışına düşmüş olabilir; ona bağlı
	# yöneticiyi yine de yükle, böylece işçi sahipsiz kalmasın.
	var ebeveynler: Array[String] = []
	for id in sira:
		var p := _metin(oturumlar[id].get("parent_id", ""))
		if p != "" and not oturumlar.has(p) and not (p in ebeveynler):
			ebeveynler.append(p)
	var aranan: Dictionary = {}
	while not ebeveynler.is_empty():
		var ids := ebeveynler.duplicate()
		ebeveynler.clear()
		for id in ids:
			aranan[id] = true
		var ek: Variant = _sorgu_parcalar("SELECT " + OTURUM_SUTUNLARI + " FROM session_v2 s WHERE " + _arsiv_filtresi + "s.id IN ", ids)
		if ek == null:
			_db_kapat()
			return _gecici_hata_yedegi(ham_dosya, simdi)
		for satir2 in ek:
			var o2: Dictionary = satir2
			var id2 := String(o2.get("id", ""))
			if id2 == "" or oturumlar.has(id2):
				continue
			oturumlar[id2] = o2
			sira.append(id2)
			var p2 := _metin(o2.get("parent_id", ""))
			if p2 != "" and not oturumlar.has(p2) and not aranan.has(p2) and not (p2 in ebeveynler):
				ebeveynler.append(p2)
	if sira.is_empty():
		_kayitlar.clear()
		_onbellek.clear()
		_sonuc.clear()
		_son_oturumlar.clear()
		_son_sira.clear()
		_son_imzalar.clear()
		_db_imza = _dosya_durum_imzasi(_db_dosya)
		_db_kapat()
		_taranmis = true
		return []

	var imzalar: Variant = _imzalar(sira)
	if imzalar == null:
		_db_kapat()
		return _gecici_hata_yedegi(ham_dosya, simdi)
	var degisenler: Array[String] = []
	for id in sira:
		var imza := String(imzalar.get(id, ""))
		var eski: Dictionary = _onbellek.get(id, {})
		if String(eski.get("imza", "")) != imza:
			degisenler.append(id)
	var mesajlar: Dictionary = {}
	var parcalar: Dictionary = {}
	if not degisenler.is_empty():
		var ms: Variant = _sorgu_parcalar("SELECT " + MESAJ_SUTUNLARI + " FROM session_message m WHERE m.session_id IN ", degisenler, " ORDER BY m.session_id, m.seq, m.time_created, m.id")
		var ps: Variant = _sorgu_parcalar("SELECT " + PARCA_SUTUNLARI + " FROM session_part p JOIN session_message m ON m.id = p.message_id WHERE p.session_id IN ", degisenler, " ORDER BY p.session_id, m.seq, p.ordinal, p.time_created, p.message_id")
		if ms == null or ps == null:
			_db_kapat()
			return _gecici_hata_yedegi(ham_dosya, simdi)
		for m in ms:
			var md: Dictionary = m
			var sid := String(md.get("session_id", ""))
			if not mesajlar.has(sid):
				mesajlar[sid] = []
			mesajlar[sid].append(md)
		for p in ps:
			var pd: Dictionary = p
			var sid2 := String(pd.get("session_id", ""))
			if not parcalar.has(sid2):
				parcalar[sid2] = []
			parcalar[sid2].append(pd)

	_son_oturumlar = oturumlar
	_son_sira = sira
	_son_imzalar = imzalar
	_db_imza = _dosya_durum_imzasi(_db_dosya)
	var sonuc := _sonucu_kur(oturumlar, sira, imzalar, mesajlar, parcalar, simdi)
	_db_kapat()
	_taranmis = true
	return sonuc


func _gecici_hata_yedegi(ham_dosya: String, simdi: float) -> Array:
	if _taranmis and ham_dosya != "" and FileAccess.file_exists(ham_dosya) and not _son_oturumlar.is_empty():
		return _yenile_bellekten(simdi)
	_taranmis = true
	return []


func _yenile_bellekten(simdi: float) -> Array:
	if _son_oturumlar.is_empty() or _son_sira.is_empty():
		return _sonuc.duplicate(true)
	return _sonucu_kur(_son_oturumlar, _son_sira, _son_imzalar, {}, {}, simdi)


func _sonucu_kur(oturumlar: Dictionary, sira: Array[String], imzalar: Dictionary, mesajlar: Dictionary, parcalar: Dictionary, simdi: float) -> Array:
	var yeni_kayitlar: Dictionary = {}
	for id in sira:
		var o: Dictionary = oturumlar[id]
		var imza := String(imzalar.get(id, ""))
		var eski: Dictionary = _onbellek.get(id, {})
		var ozet: Dictionary
		var kayit: Dictionary
		if String(eski.get("imza", "")) == imza and eski.has("ozet"):
			ozet = eski["ozet"]
			kayit = _kayit_olustur(o, ozet, simdi)
		else:
			ozet = _ozet_olustur(o, mesajlar.get(id, []), parcalar.get(id, []))
			kayit = _kayit_olustur(o, ozet, simdi)
			_onbellek[id] = {"imza": imza, "ozet": ozet}
		yeni_kayitlar[kod + ":" + id] = kayit
	_kayitlar = yeni_kayitlar
	for id in _onbellek.keys():
		if not oturumlar.has(String(id)):
			_onbellek.erase(id)

	var kok_eslesme: Dictionary = {}
	for id in sira:
		kok_eslesme[id] = _kok_bul(id, oturumlar)
	# İç içe alt agentların tamamı kök yöneticiye bağlanır; Puantaj anahtarı da kökü gösterir.
	for id in sira:
		var kok_id := String(kok_eslesme.get(id, ""))
		if kok_id != "" and kok_id != id:
			_kayitlar[kod + ":" + id]["ana"] = kod + ":" + kok_id
	var sonuc: Array = []
	for id in sira:
		var o: Dictionary = oturumlar[id]
		if _metin(o.get("parent_id", "")) != "":
			continue
		var ozet: Dictionary = _onbellek[id]["ozet"]
		var isciler: Array = []
		var aktif_cocuk := false
		var ebeveyn_bosta := (_zaman(o.get("time_idle", 0)) > 0.0 and not _etkin_calisiyor(o, ozet))
		var ebeveyn_son := float(ozet.get("last_active", 0.0))
		for cid in sira:
			if cid == id or String(kok_eslesme.get(cid, "")) != id:
				continue
			var co: Dictionary = oturumlar[cid]
			var coz: Dictionary = _onbellek[cid]["ozet"]
			var w := _isci_olustur(co, coz, simdi, ebeveyn_bosta)
			var wyas := maxf(0.0, simdi - float(w.get("last_active", 0.0)))
			if String(w["state"]) == "working":
				aktif_cocuk = true
				isciler.append(w)
				continue
			if wyas > Okuyucu.ISCI_PENCERESI:
				continue
			if String(w["state"]) == "done" and wyas > 600.0:
				continue
			if ebeveyn_bosta and (wyas > 600.0 or float(w.get("last_active", 0.0)) < ebeveyn_son - 30.0):
				continue
			isciler.append(w)
		isciler.sort_custom(func(a, b): return float(a["last_active"]) > float(b["last_active"]))
		var m := _mudur_olustur(o, ozet, aktif_cocuk, simdi)
		m["workers"] = isciler
		sonuc.append({"m": m, "proje": String(o.get("directory", "")), "mt": float(m["last_active"]), "ilk": String(ozet.get("ilk_user", ""))})
	sonuc.sort_custom(func(a, b): return float(a["m"]["last_active"]) > float(b["m"]["last_active"]))
	_sonuc = sonuc.duplicate(true)
	return sonuc


func _dosya_durum_imzasi(dosya: String) -> String:
	if dosya == "" or not FileAccess.file_exists(dosya):
		return ""
	var mt := FileAccess.get_modified_time(dosya)
	var f := FileAccess.open(dosya, FileAccess.READ)
	var sz := f.get_length() if f != null else -1
	if f != null:
		f.close()
	var wal := dosya + "-wal"
	var wmt := FileAccess.get_modified_time(wal) if FileAccess.file_exists(wal) else 0
	var wsz := 0
	if FileAccess.file_exists(wal):
		var wf := FileAccess.open(wal, FileAccess.READ)
		if wf != null:
			wsz = wf.get_length()
			wf.close()
	var shm := dosya + "-shm"
	var smt := FileAccess.get_modified_time(shm) if FileAccess.file_exists(shm) else 0
	return "%s:%d:%s:%d:%s" % [str(mt), sz, str(wmt), wsz, str(smt)]


func _kok_bul(id: String, oturumlar: Dictionary) -> String:
	var simdi := id
	var gorulen := {}
	while true:
		if gorulen.has(simdi):
			return ""
		gorulen[simdi] = true
		if not oturumlar.has(simdi):
			return ""
		var o: Dictionary = oturumlar[simdi]
		var parent := _metin(o.get("parent_id", ""))
		if parent == "":
			return simdi
		if not oturumlar.has(parent):
			return ""
		simdi = parent
	return ""


func kapat() -> void:
	_db_kapat()
	_onbellek.clear()
	_kayitlar.clear()
	_sonuc.clear()
	_son_oturumlar.clear()
	_son_sira.clear()
	_son_imzalar.clear()
	_db_imza = ""
	_v2_ok_yol = ""
	_son_kontrol = 0.0
	_taranmis = false
	salt_okunur = false


# ---------------------------------------------------------------- SQLite (salt okunur)

func _baglan() -> bool:
	salt_okunur = false
	_db = null
	_cli_sqlite = ""
	_db_modu = ""
	_db_dosya = _mutlak(db_yol)
	if _db_dosya == "":
		hata = "OpenCode veritabanı yolu boş."   # dil: yok (iç hata)
		return false
	if DirAccess.dir_exists_absolute(_db_dosya) or _db_dosya.ends_with(".jsonl"):
		hata = "OpenCode eski JSONL düzeni desteklenmiyor; V2 SQLite veritabanı gerekli."   # dil: yok (iç hata)
		return false
	if not FileAccess.file_exists(_db_dosya):
		if _eski_depo_var():
			hata = "OpenCode eski JSONL deposu bulundu; V2 SQLite veritabanı gerekli."   # dil: yok (iç hata)
		else:
			hata = "OpenCode veritabanı yok: " + db_yol   # dil: yok (iç hata)
		return false
	# Resmî Godot derlemelerinde SQLite3 modülü bulunmayabilir. Varsa URI mode=ro
	# ile açılır; yoksa aynı salt-okunur sözleşme için sqlite3 -readonly kullanılır.
	if ClassDB.class_exists("SQLite3"):
		_db = ClassDB.instantiate("SQLite3")
		var uri := "file:" + _uri_yol(_db_dosya) + ("?immutable=1" if _wal_bos(_db_dosya) else "?mode=ro")
		if int(_db.open(uri)) != OK:
			hata = "OpenCode SQLite salt okunur açılamadı: " + String(_db.get_last_error_message())   # dil: yok (iç hata)
			_db = null
			return false
		_db.query("PRAGMA query_only = ON")
		var q: Variant = _db.query("PRAGMA query_only")
		if q.is_empty() or int(q[0].get("query_only", 0)) != 1:
			hata = "OpenCode SQLite salt okunur kipi doğrulanamadı."   # dil: yok (iç hata)
			_db_kapat()
			return false
		_db_modu = "sqlite3"
		salt_okunur = true
		return true
	_cli_sqlite = OturumAdaptor.komut_coz("sqlite3", ["/usr/bin/sqlite3"])
	if _cli_sqlite == "":
		hata = "Godot SQLite3 modülü ve sqlite3 komutu bulunamadı."   # dil: yok (iç hata)
		return false
	_db_modu = "sqlite3_cli"
	salt_okunur = true
	return true


func _db_kapat() -> void:
	if _db != null:
		_db.close()
	_db = null
	_cli_sqlite = ""
	_db_modu = ""


func _sorgu(sql: String, params: Array = []):
	if _db_modu == "sqlite3":
		var sonuc = _db.query_with_bindings(sql, params)
		if _db.has_method("get_last_error_message"):
			var hata_metni := String(_db.get_last_error_message())
			if hata_metni != "":
				hata = "OpenCode SQLite sorgusu başarısız: " + hata_metni   # dil: yok (iç hata)
				return null
		return sonuc
	if _db_modu == "sqlite3_cli":
		var sorgu_sql := _sql_bind(sql, params)
		var out: Array = []
		var cli_args: Array[String]
		if _wal_bos(_db_dosya):
			cli_args = ["-json", "file:" + _uri_yol(_db_dosya) + "?immutable=1", sorgu_sql]
		else:
			cli_args = ["-readonly", "-cmd", ".timeout 1500", "-json", _db_dosya, sorgu_sql]
		var kod_rc := OS.execute(_cli_sqlite, cli_args, out, true)
		var ham := "".join(out).strip_edges()
		if kod_rc == 0:
			if ham == "":
				return []
			var veri = JSON.parse_string(ham)
			if veri is Array:
				return veri
		# Canlı WAL kilidi / eksik -shm durumunda salt okunur geçici kopyadan oku (kaynağa asla yazma).
		var ust_sql := sorgu_sql.strip_edges().to_upper()
		if not _wal_bos(_db_dosya) and (ust_sql.begins_with("SELECT") or ust_sql.begins_with("PRAGMA")):
			var kopya_veri: Variant = _kopya_sorgu(sorgu_sql)
			if kopya_veri != null:
				return kopya_veri
		hata = "OpenCode SQLite salt okunur sorgusu başarısız: " + (ham if ham != "" else ("exit " + str(kod_rc)))   # dil: yok (iç hata)
		return null
	hata = "OpenCode SQLite bağlantısı kapalı."   # dil: yok (iç hata)
	return null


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


func _kopya_sorgu(sorgu_sql: String) -> Variant:
	var tmp := PlatformYol.gecici()
	if tmp == "" or _db_dosya == "":
		return null
	var temel := "%s/overtime_oc_%d_%d.db" % [tmp.trim_suffix("/"), OS.get_process_id(), OS.get_thread_caller_id()]
	var dosyalar := [temel, temel + "-wal", temel + "-shm"]
	for d in dosyalar:
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(d)
	if not _dosya_kopyala_ikili(_db_dosya, temel):
		return null
	_dosya_kopyala_ikili(_db_dosya + "-wal", temel + "-wal")
	_dosya_kopyala_ikili(_db_dosya + "-shm", temel + "-shm")
	var out: Array = []
	var rc := OS.execute(_cli_sqlite, ["-json", temel, sorgu_sql], out, true)
	for d in dosyalar:
		if FileAccess.file_exists(d):
			DirAccess.remove_absolute(d)
	if rc != 0:
		return null
	var metin := "".join(out).strip_edges()
	if metin == "":
		return []
	var veri = JSON.parse_string(metin)
	return veri if (veri is Array) else null


func _sorgu_parcalar(base_sql: String, ids: Array, sonra := ""):
	var sonuc: Array = []
	for bas in range(0, ids.size(), 100):
		var parca := ids.slice(bas, mini(ids.size(), bas + 100))
		var satirlar: Variant = _sorgu(base_sql + "(" + _yerler(parca.size()) + ")" + sonra, parca)
		if satirlar == null:
			return null
		sonuc.append_array(satirlar)
	return sonuc


func _boru_metin(dosya: FileAccess) -> String:
	if dosya == null:
		return ""
	var bayt := PackedByteArray()
	while true:
		var parca := dosya.get_buffer(65536)
		if parca.is_empty():
			break
		bayt += parca
	return bayt.get_string_from_utf8()


func _v2_semasi_var() -> bool:
	if not _test_modu and _v2_ok_yol != "" and _v2_ok_yol == _db_dosya:
		return true
	var satirlar: Variant = _sorgu("SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('session_v2', 'session_message', 'session_part', 'session', 'message', 'part')")
	if satirlar == null:
		return false
	var adlar: Dictionary = {}
	for s in satirlar:
		adlar[String(s.get("name", ""))] = true
	if adlar.has("session_v2") and adlar.has("session_message") and adlar.has("session_part"):
		_arsiv_filtresi = ""
		var cols: Variant = _sorgu("PRAGMA table_info(session_v2)")
		if cols is Array:
			for c in cols:
				if c is Dictionary and String(c.get("name", "")) == "time_archived":
					_arsiv_filtresi = "(s.time_archived IS NULL OR s.time_archived = 0) AND "
					break
		_v2_ok_yol = _db_dosya
		return true
	_v2_ok_yol = ""
	if adlar.has("session") or adlar.has("message") or adlar.has("part"):
		hata = "OpenCode V1/JSONL şeması desteklenmiyor; V2 session_v2/session_message/session_part gerekli."   # dil: yok (iç hata)
	else:
		hata = "OpenCode V2 şeması eksik: session_v2/session_message/session_part."   # dil: yok (iç hata)
	return false


func _imzalar(ids: Array):
	if ids.is_empty():
		return {}
	var sql := """SELECT s.id, s.time_updated, s.time_busy, s.time_idle,
		COALESCE((SELECT MAX(m.time_updated) FROM session_message m WHERE m.session_id = s.id), 0) AS message_time,
		COALESCE((SELECT MAX(m.id) FROM session_message m WHERE m.session_id = s.id), '') AS message_id,
		COALESCE((SELECT MAX(p.time_updated) FROM session_part p WHERE p.session_id = s.id), 0) AS part_time,
		COALESCE((SELECT MAX(p.message_id || ':' || CAST(p.ordinal AS TEXT)) FROM session_part p WHERE p.session_id = s.id), '') AS part_id
		FROM session_v2 s WHERE s.id IN """
	var satirlar: Variant = _sorgu_parcalar(sql, ids)
	if satirlar == null:
		return null
	if satirlar.is_empty():
		return {}
	var out: Dictionary = {}
	for s in satirlar:
		var id := String(s.get("id", ""))
		out[id] = "%s|%s|%s|%s|%s|%s|%s|%s" % [s.get("time_updated", 0), s.get("time_busy", ""), s.get("time_idle", ""), s.get("message_time", 0), s.get("message_id", ""), s.get("part_time", 0), s.get("part_id", ""), s.get("id", "")]
	return out


func _yerler(n: int) -> String:
	var a: Array[String] = []
	for i in n:
		a.append("?")
	return ",".join(a)


func _sql_bind(sql: String, params: Array) -> String:
	var out := ""
	var p := 0
	var tirnak := false
	var i := 0
	while i < sql.length():
		var c := sql[i]
		if c == "'":
			tirnak = not tirnak
			out += c
		elif c == "?" and not tirnak and p < params.size():
			out += _sql_deger(params[p])
			p += 1
		else:
			out += c
		i += 1
	return out


func _sql_deger(v) -> String:
	if v == null:
		return "NULL"
	if v is bool:
		return "1" if v else "0"
	if v is int or v is float:
		return str(v)
	return "'" + String(v).replace("'", "''") + "'"


func _mutlak(yol: String) -> String:
	if yol.begins_with("res://") or yol.begins_with("user://"):
		return ProjectSettings.globalize_path(yol)
	return yol


func _uri_yol(yol: String) -> String:
	return yol.replace("%", "%25").replace("?", "%3F").replace("#", "%23")


func _wal_bos(dosya: String) -> bool:
	var wal := dosya + "-wal"
	if not FileAccess.file_exists(wal):
		return true
	var f := FileAccess.open(wal, FileAccess.READ)
	if f == null:
		return false
	var bos := f.get_length() == 0
	f.close()
	return bos


func _eski_depo_var() -> bool:
	var kok := db_yol.get_base_dir()
	for p in [kok + "/storage", kok + "/storage/session", kok + "/session"]:
		if DirAccess.dir_exists_absolute(_mutlak(p)):
			return true
	return false


# ---------------------------------------------------------------- V2 içerik özeti

func _ozet_olustur(oturum: Dictionary, mesajlar: Array, parcalar: Array) -> Dictionary:
	var ozet := {
		"ilk_user": "", "son_user": "", "son_assistant": "",
		"message_count": 0, "user_count": 0, "assistant_count": 0, "idle_count": 0,
		"part_count": parcalar.size(), "tool_count": 0,
		"last_tool": "", "last_tool_state": "", "last_tool_ts": 0.0,
		"active_skill": "", "skills": [],
		"pending_approval": "", "approval_pending": false, "approval_evidence": false,
		"context_tokens": 0, "tokens": {}, "model": "",
		"has_idle": false, "idle_outcome": _metin(oturum.get("idle_outcome", "")),
		"idle_ts": 0.0, "last_active": 0.0, "events": []
	}
	var parca_map: Dictionary = {}
	for p in parcalar:
		var pd: Dictionary = p
		var mid := String(pd.get("message_id", ""))
		if not parca_map.has(mid):
			parca_map[mid] = []
		parca_map[mid].append(pd)
	var seq_map: Dictionary = {}
	var olaylar: Array = ozet["events"]
	var son_olay := 0
	for m in mesajlar:
		var md: Dictionary = m
		var mid := String(md.get("id", ""))
		var tip := String(md.get("type", ""))
		var seq := OturumAdaptor.tamsayi(md.get("seq", 0))
		seq_map[mid] = seq
		var ts := _zaman(md.get("time_created", 0))
		son_olay += 1
		if tip not in ["user", "assistant", "idle"]:
			continue
		ozet["message_count"] = int(ozet["message_count"]) + 1
		if tip == "user":
			ozet["user_count"] = int(ozet["user_count"]) + 1
			var metin := _metin(md.get("text", "")).strip_edges()
			if metin == "":
				metin = _metin(md.get("content_text", "")).strip_edges()
			if metin != "":
				if String(ozet["ilk_user"]) == "":
					ozet["ilk_user"] = metin
				ozet["son_user"] = metin
				olaylar.append({"ts": ts, "tip": "user", "metin": metin, "sira": seq, "olay": son_olay})
		elif tip == "assistant":
			ozet["assistant_count"] = int(ozet["assistant_count"]) + 1
			var metin := _assistant_metni(md, parca_map.get(mid, []))
			if metin != "":
				ozet["son_assistant"] = metin
			if md.get("token_input", null) != null:
				var tokenler := {
					"input": md.get("token_input", 0), "output": md.get("token_output", 0),
					"reasoning": md.get("token_reasoning", 0),
					"cache": {"read": md.get("token_cache_read", 0), "write": md.get("token_cache_write", 0)}
				}
				ozet["tokens"] = tokenler
				ozet["context_tokens"] = _baglam_tokenleri(tokenler)
			ozet["model"] = _metin(md.get("model_id", ""))
			var tamam := _zaman(md.get("completed", 0))
			var at := maxf(ts, tamam)
			if metin != "":
				olaylar.append({"ts": at, "tip": "assistant", "metin": metin, "sira": seq, "olay": son_olay})
		else:
			ozet["idle_count"] = int(ozet["idle_count"]) + 1
			ozet["has_idle"] = true
			ozet["idle_ts"] = maxf(float(ozet["idle_ts"]), ts)
			var outcome := _metin(md.get("outcome", ""))
			if outcome != "":
				ozet["idle_outcome"] = outcome
			olaylar.append({"ts": ts, "tip": "idle", "metin": "", "sira": seq, "olay": son_olay})

	var gorulen: Dictionary = {}
	for p in parcalar:
		var pd: Dictionary = p
		if String(pd.get("type", "")) != "tool":
			continue
		var ad := _metin(pd.get("tool_name", pd.get("call_id", "tool")))
		if ad == "":
			ad = "tool"
		var kimlik := _metin(pd.get("call_id", pd.get("tool_id", "")))
		if kimlik == "":
			kimlik = String(pd.get("message_id", "")) + ":" + String(pd.get("ordinal", 0))
		if gorulen.has(kimlik):
			continue
		gorulen[kimlik] = true
		var durum := _metin(pd.get("tool_state", "unknown"))
		if durum == "":
			durum = "unknown"
		var bas := _zaman(pd.get("tool_created", 0))
		if bas <= 0.0:
			bas = _zaman(pd.get("time_created", 0))
		var bitis := _zaman(pd.get("tool_completed", 0))
		if bitis <= 0.0 and durum in ["completed", "error"]:
			bitis = _zaman(pd.get("time_updated", 0))
		bitis = maxf(bas, bitis)
		ozet["tool_count"] = int(ozet["tool_count"]) + 1
		ozet["last_tool"] = ad
		var norm_ad := OturumAdaptor.arac_norm(ad)
		if norm_ad == "Skill":
			var sid := _metin(pd.get("skill_id", ""))
			if sid != "":
				OturumAdaptor.skill_ekle(ozet, sid)
		else:
			var fp := _metin(pd.get("file_path", ""))
			if fp != "":
				var sk := OturumAdaptor.skill_yoldan(fp)
				if sk != "":
					OturumAdaptor.skill_ekle(ozet, sk)
		ozet["last_tool_state"] = durum
		ozet["last_tool_ts"] = maxf(float(ozet["last_tool_ts"]), bitis)
		var seq := OturumAdaptor.tamsayi(seq_map.get(String(pd.get("message_id", "")), 0))
		var ordinal := OturumAdaptor.tamsayi(pd.get("ordinal", 0))
		son_olay += 1
		olaylar.append({"ts": bas, "tip": "tool_start", "arac": ad, "sira": seq, "olay": son_olay, "parca": ordinal})
		if bitis > bas and durum in ["completed", "error"]:
			son_olay += 1
			olaylar.append({"ts": bitis, "tip": "tool_end", "arac": ad, "sira": seq, "olay": son_olay, "parca": ordinal})
		if _onay_araci_mi(ad, _metin(pd.get("approval_kind", ""))):
			ozet["approval_evidence"] = true
			if durum in ["running", "streaming", "pending", "waiting"]:
				ozet["approval_pending"] = true
				var soru := _metin(pd.get("question", "")).strip_edges()
				if soru == "":
					soru = _metin(pd.get("question_header", "")).strip_edges()
				ozet["pending_approval"] = soru
	olaylar.sort_custom(func(a, b):
		if float(a["ts"]) != float(b["ts"]):
			return float(a["ts"]) < float(b["ts"])
		if int(a["sira"]) != int(b["sira"]):
			return int(a["sira"]) < int(b["sira"])
		if int(a.get("parca", -1)) != int(b.get("parca", -1)):
			return int(a.get("parca", -1)) < int(b.get("parca", -1))
		return int(a["olay"]) < int(b["olay"])
	)
	var son := maxf(_zaman(oturum.get("time_updated", 0)), _zaman(oturum.get("time_idle", 0)))
	son = maxf(son, _zaman(oturum.get("time_busy", 0)))
	for e in olaylar:
		son = maxf(son, float(e["ts"]))
	if son <= 0.0:
		son = _zaman(oturum.get("time_created", 0))
	ozet["last_active"] = son
	if int(ozet["context_tokens"]) <= 0:
		ozet["context_tokens"] = _oturum_baglam(oturum)
	return ozet


func _assistant_metni(mesaj: Dictionary, parcalar: Array) -> String:
	var metinler: Array[String] = []
	for p in parcalar:
		var pd: Dictionary = p
		if String(pd.get("type", "")) != "text":
			continue
		var t := _metin(pd.get("text", "")).strip_edges()
		if t != "":
			metinler.append(t)
	if metinler.is_empty():
		var t := _metin(mesaj.get("content_text", "")).strip_edges()
		if t != "":
			metinler.append(t)
	return "\n".join(metinler)


func _onay_araci_mi(ad: String, kind: String) -> bool:
	var a := ad.to_lower()
	if a in ["question", "ask_user", "ask-user", "request_approval", "request-approval", "approval"]:
		return true
	return kind == "question"


func _zaman(v, varsayilan := 0.0) -> float:
	return varsayilan if v == null else OturumAdaptor.zaman(v, varsayilan)


func _metin(v) -> String:
	return "" if v == null else String(v)


func _baglam_tokenleri(t: Dictionary) -> int:
	var cache: Dictionary = t.get("cache", {}) if t.get("cache") is Dictionary else {}
	return OturumAdaptor.tamsayi(t.get("input", 0)) + OturumAdaptor.tamsayi(cache.get("read", 0)) + OturumAdaptor.tamsayi(cache.get("write", 0))


func _oturum_baglam(o: Dictionary) -> int:
	return OturumAdaptor.tamsayi(o.get("tokens_input", 0)) + OturumAdaptor.tamsayi(o.get("tokens_cache_read", 0)) + OturumAdaptor.tamsayi(o.get("tokens_cache_write", 0))


# ---------------------------------------------------------------- normalize + Puantaj

func _etkin_calisiyor(oturum: Dictionary, ozet: Dictionary) -> bool:
	var tb := _zaman(oturum.get("time_busy", 0))
	var ti := _zaman(oturum.get("time_idle", 0))
	if tb > 0.0 and (ti <= 0.0 or tb > ti):
		return true
	var ts_state := String(ozet.get("last_tool_state", ""))
	if ts_state in ["running", "streaming", "pending", "waiting"]:
		var lt := float(ozet.get("last_tool_ts", 0.0))
		if ti <= 0.0 or lt > ti:
			return true
	return false


func _durum(oturum: Dictionary, ozet: Dictionary, aktif_cocuk: bool, simdi: float) -> String:
	if bool(ozet.get("approval_pending", false)):
		return "waiting"
	if aktif_cocuk:
		return "delegating"
	var yas := maxf(0.0, simdi - float(ozet.get("last_active", 0.0)))
	if _etkin_calisiyor(oturum, ozet) and yas < 30.0 * 60.0:
		return "working"
	if yas >= OturumAdaptor.MUDUR_UZAK:
		return "away"
	var outcome := _metin(oturum.get("idle_outcome", ""))
	if outcome == "":
		outcome = _metin(ozet.get("idle_outcome", ""))
	if outcome in ["failed", "interrupted"]:
		return "idle"
	return "idle"


func _isci_durumu(oturum: Dictionary, ozet: Dictionary, simdi: float, ebeveyn_bosta := false) -> String:
	if bool(ozet.get("approval_pending", false)):
		return "working"
	if _etkin_calisiyor(oturum, ozet):
		var yas := maxf(0.0, simdi - float(ozet.get("last_active", 0.0)))
		return "working" if yas < 5.0 * 60.0 else "stale"
	if bool(ozet.get("has_idle", false)) or _zaman(oturum.get("time_idle", 0)) > 0.0 or _metin(oturum.get("idle_outcome", "")) != "" or ebeveyn_bosta:
		return "done"
	return "stale"


func _baslik(oturum: Dictionary, ozet: Dictionary) -> String:
	var t := _metin(oturum.get("title", "")).strip_edges()
	if t == "":
		t = String(ozet.get("ilk_user", "")).strip_edges()
	if t == "":
		t = Dil.t("OpenCode oturumu")
	return OturumAdaptor.kisalt(t, 160)


func _mudur_olustur(oturum: Dictionary, ozet: Dictionary, aktif_cocuk: bool, simdi: float) -> Dictionary:
	var id := String(oturum.get("id", ""))
	var cwd := String(oturum.get("directory", ""))
	var baslik := _baslik(oturum, ozet)
	var son_metin := OturumAdaptor.kisalt(String(ozet.get("son_assistant", "")), 500)
	var m := OturumAdaptor.yeni_mudur(id, kod, cwd, baslik, float(ozet.get("last_active", 0.0)))
	m["state"] = _durum(oturum, ozet, aktif_cocuk, simdi)
	m["durum_guveni"] = "kesin"
	m["last_text"] = son_metin
	m["son_mesaj"] = son_metin
	m["recap"] = son_metin
	m["guncel_is"] = OturumAdaptor.kisalt(son_metin, 160) if son_metin != "" else baslik
	m["_son_istek"] = OturumAdaptor.kisalt(String(ozet.get("son_user", "")), 400)
	m["ilk_istek"] = OturumAdaptor.kisalt(String(ozet.get("ilk_user", "")), 400)
	m["soru"] = OturumAdaptor.kisalt(String(ozet.get("pending_approval", "")), 240)
	m["current_step"] = String(ozet.get("last_tool", ""))
	m["last_tool"] = String(ozet.get("last_tool", ""))
	m["last_tool_state"] = String(ozet.get("last_tool_state", ""))
	m["active_skill"] = String(ozet.get("active_skill", ""))
	m["skills"] = (ozet.get("skills", []) as Array).duplicate()
	m["tool_count"] = int(ozet.get("tool_count", 0))
	m["message_count"] = int(ozet.get("message_count", 0))
	m["part_count"] = int(ozet.get("part_count", 0))
	m["context_tokens"] = int(ozet.get("context_tokens", 0))
	m["baglam_token"] = int(ozet.get("context_tokens", 0))
	m["context_window"] = 0
	m["arac_say"] = int(ozet.get("tool_count", 0))
	m["tokens"] = ozet.get("tokens", {}).duplicate(true)
	m["tokens_input"] = OturumAdaptor.tamsayi(oturum.get("tokens_input", 0))
	m["tokens_output"] = OturumAdaptor.tamsayi(oturum.get("tokens_output", 0))
	m["tokens_reasoning"] = OturumAdaptor.tamsayi(oturum.get("tokens_reasoning", 0))
	m["tokens_cache_read"] = OturumAdaptor.tamsayi(oturum.get("tokens_cache_read", 0))
	m["tokens_cache_write"] = OturumAdaptor.tamsayi(oturum.get("tokens_cache_write", 0))
	m["approval_evidence"] = bool(ozet.get("approval_evidence", false))
	m["time_created"] = _zaman(oturum.get("time_created", 0))
	m["time_updated"] = _zaman(oturum.get("time_updated", 0))
	m["time_idle"] = _zaman(oturum.get("time_idle", 0))
	m["time_busy"] = _zaman(oturum.get("time_busy", 0))
	m["idle_outcome"] = _metin(oturum.get("idle_outcome", ""))
	var basarisiz: bool = String(m["idle_outcome"]) in ["failed", "interrupted"]
	m["tur_bitti"] = m["state"] not in ["working", "delegating", "waiting"] and not basarisiz
	m["son_tur_kaynak"] = "bilinmiyor" if basarisiz else "insan"
	var bekliyor := String(ozet.get("last_tool_state", "")) in ["running", "streaming", "pending", "waiting"]
	m["bekleyen_arac"] = bekliyor and m["state"] in ["working", "waiting"]
	m["bekleyen_arac_ad"] = String(ozet.get("last_tool", "")) if m["bekleyen_arac"] else ""
	m["bekleyen_arac_ts"] = float(ozet.get("last_tool_ts", 0.0)) if m["bekleyen_arac"] else 0.0
	m["hedef"] = _hedef(id, cwd)
	return m


func _isci_olustur(oturum: Dictionary, ozet: Dictionary, simdi: float, ebeveyn_bosta := false) -> Dictionary:
	var id := String(oturum.get("id", ""))
	var parent := _metin(oturum.get("parent_id", ""))
	var cwd := String(oturum.get("directory", ""))
	var baslik := _baslik(oturum, ozet)
	var baslangic := _zaman(oturum.get("time_busy", 0))
	if baslangic <= 0.0:
		baslangic = _zaman(oturum.get("time_created", 0))
	var tip := _metin(oturum.get("agent", "")).strip_edges()
	if tip == "":
		tip = "serbest"
	var w := OturumAdaptor.yeni_isci(id, kod, tip, baslik, baslangic)
	w["state"] = _isci_durumu(oturum, ozet, simdi, ebeveyn_bosta)
	w["durum_guveni"] = "kesin"
	w["last_active"] = float(ozet.get("last_active", baslangic))
	w["tool_count"] = int(ozet.get("tool_count", 0))
	w["last_tool"] = String(ozet.get("last_tool", ""))
	w["last_tool_state"] = String(ozet.get("last_tool_state", ""))
	w["active_skill"] = String(ozet.get("active_skill", ""))
	w["skills"] = (ozet.get("skills", []) as Array).duplicate()
	w["model"] = _model_adi(_metin(oturum.get("model", "")), _metin(ozet.get("model", "")))
	w["title"] = baslik
	w["parent_id"] = parent
	w["context_tokens"] = int(ozet.get("context_tokens", 0))
	w["baglam_token"] = int(ozet.get("context_tokens", 0))
	w["context_window"] = 0
	w["approval_evidence"] = bool(ozet.get("approval_evidence", false))
	w["hedef"] = _hedef(id, cwd)
	return w


func _hedef(native_id: String, cwd: String) -> Dictionary:
	if _masaustu_etkin and komut_ayari == "" and OturumAdaptor.masaustu_uygulama_var(["OpenCode.app"]):
		var url := ("opencode://open-project?directory=" + cwd.uri_encode()) if cwd != "" else "opencode://"
		return {"acilabilir": true, "cevap_verilebilir": true, "strateji": "opencode_desktop",
			"url": url, "cwd": cwd, "native_id": native_id, "otomatik_yapistir": true}
	return OturumAdaptor.cli_hedef(kod, native_id, cwd, komut, ["--session", native_id, cwd])


func _model_adi(oturum_model: String, mesaj_model: String) -> String:
	for s in [mesaj_model, oturum_model]:
		if s == "":
			continue
		var t: String = s.strip_edges()
		# OpenCode çoğu yerde düz model ID'si saklar ("hy4", "glm", ...).
		# Yalnız gerçekten JSON object/array görünümündeki değerleri parse et.
		if not (t.begins_with("{") or t.begins_with("[")):
			return s
		var json := JSON.new()
		if json.parse(s) != OK:
			return s
		if json.data is Dictionary:
			var ad := _metin(json.data.get("id", json.data.get("modelID", "")))
			if ad != "":
				return ad
		if json.data is Array:
			for v in json.data:
				if v is String and String(v) != "":
					return String(v)
		continue
	return ""


func _kayit_olustur(oturum: Dictionary, ozet: Dictionary, simdi: float) -> Dictionary:
	var id := String(oturum.get("id", ""))
	var parent := _metin(oturum.get("parent_id", ""))
	var cwd := String(oturum.get("directory", ""))
	var isci := parent != ""
	var r := OturumAdaptor.kayit_yeni("i" if isci else "m", cwd, 300.0 if isci else 600.0)
	r["baslik"] = _baslik(oturum, ozet)
	r["ilk_istek"] = OturumAdaptor.kisalt(String(ozet.get("ilk_user", "")), 400)
	r["son_istek"] = OturumAdaptor.kisalt(String(ozet.get("son_user", "")), 400)
	r["guncel"] = OturumAdaptor.kisalt(String(ozet.get("son_assistant", "")), 400)
	r["cwd"] = cwd
	r["agent"] = _metin(oturum.get("agent", ""))
	r["desc"] = r["baslik"]
	if isci:
		r["ana"] = kod + ":" + parent
	for e in ozet.get("events", []):
		var ts := float(e.get("ts", 0.0))
		match String(e.get("tip", "")):
			"user":
				OturumAdaptor.kayit_mesaj(r, ts, "user", String(e.get("metin", "")))
			"assistant":
				OturumAdaptor.kayit_mesaj(r, ts, "assistant", String(e.get("metin", "")))
			"tool_start":
				OturumAdaptor.kayit_mesaj(r, ts, "assistant", "", false, String(e.get("arac", "")), true)
			"tool_end":
				OturumAdaptor.kayit_mesaj(r, ts, "user", "", false, "", false, true)
			"idle":
				OturumAdaptor.kayit_mesaj(r, ts, "assistant", "", true)
				if isci:
					OturumAdaptor.kayit_bitir(r, ts)
	if not bool(ozet.get("has_idle", false)):
		var idle_ts := _zaman(oturum.get("time_idle", 0))
		if idle_ts > 0.0:
			OturumAdaptor.kayit_mesaj(r, idle_ts, "assistant", "", true)
			if isci:
				OturumAdaptor.kayit_bitir(r, idle_ts)
	# kayit_mesaj user olaylarında güncel metni temizler; V2 özeti sonunda
	# normalize edilmiş son asistan metnini geri yaz.
	r["guncel"] = OturumAdaptor.kisalt(String(ozet.get("son_assistant", "")), 400)
	if isci:
		r["bitti"] = bool(ozet.get("has_idle", false)) and not bool(ozet.get("approval_pending", false)) and _durum(oturum, ozet, false, simdi) == "idle"
	return r
