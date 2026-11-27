class_name HookKopru
extends RefCounted
## v10.4 E6: isteğe bağlı "hook köprüsü" (yalnız Windows). Claude Code izin istediğinde ~/.claude/settings.json'a eklenen salt-gözlemci iki hook
## olay JSON'unu %LOCALAPPDATA%/Overtime/hook/*.json olarak bırakır; uygulama okur ve siler. Hook stdout/decision üretmez.
## settings.json'a YALNIZ kullanıcı onayıyla (tepsi diyaloğu) yazılır; geri alma: değişmediyse bayt bayt yedek, değiştiyse yalnız işaretli girdiler.
## Test güvenliği: OFIS_TEST=1 iken OFIS_HOOK_SETTINGS verilmediyse her yazma işlemi hata döner, hiçbir dosyaya dokunulmaz.
## Ortam: OFIS_HOOK_SETTINGS (settings yolu), OFIS_HOOK_KLASOR (biriktirme klasörü), OFIS_HOOK_YEDEK (yedek klasörü; testte user://hook_kopru_test).

const ISARET := "# overtime-hook"
const KOMUT := "$d=Join-Path $env:LOCALAPPDATA 'Overtime\\hook'; if(Test-Path $d){[Console]::InputEncoding=[Text.Encoding]::UTF8; [IO.File]::WriteAllText((Join-Path $d ([guid]::NewGuid().ToString('N')+'.json')),[Console]::In.ReadToEnd())} # overtime-hook v1"
const GIRDILER := [["PermissionRequest", ""], ["Notification", "permission_prompt"]]
const ESKI_SN := 600.0     ## bundan eski biriktirme dosyası gösterilmeden silinir
const BIRLES_SN := 30.0    ## aynı oturumda PermissionRequest + permission_prompt bu süre içinde tek olay
const BOZUK_BEKLE_SN := 3.0  ## ayrıştırılamayan dosya bu süreden gençse yarım yazılmış olabilir: bırak

var bozuk := 0                       ## silinen bozuk dosya sayısı
var _son := {}                       ## sid -> {olay, ts, tuketildi} (birleştirme)


# ------------------------------------------------------------------ yollar
static func desteklenir() -> bool:
	return OS.get_name() == "Windows"


static func ayar_yolu() -> String:
	var o := OS.get_environment("OFIS_HOOK_SETTINGS")
	if o != "":
		return o.replace("\\", "/")
	return PlatformYol.ev() + "/.claude/settings.json"


static func klasor() -> String:
	var o := OS.get_environment("OFIS_HOOK_KLASOR")
	if o != "":
		return o.replace("\\", "/").trim_suffix("/")
	var la := OS.get_environment("LOCALAPPDATA")
	return (la.replace("\\", "/").trim_suffix("/") + "/Overtime/hook") if la != "" else ""


static func yedek_klasoru() -> String:
	var o := OS.get_environment("OFIS_HOOK_YEDEK")
	if o != "":
		return o.replace("\\", "/").trim_suffix("/")
	return "user://hook_kopru_test" if OS.get_environment("OFIS_TEST") == "1" else "user://hook_kopru"


## Yazma izni: "" = serbest, aksi hâlde hata metni. OFIS_TEST=1 + override yok -> gerçek settings.json'a asla yazılmaz.
static func _yazma_hatasi() -> String:
	if OS.get_environment("OFIS_TEST") == "1" and OS.get_environment("OFIS_HOOK_SETTINGS") == "":
		return Dil.t("Test modunda gerçek ayar dosyasına yazılmaz (OFIS_HOOK_SETTINGS gerekli).")
	if not desteklenir() and OS.get_environment("OFIS_HOOK_SETTINGS") == "":
		return Dil.t("Hook köprüsü yalnız Windows'ta desteklenir.")
	return ""


# ------------------------------------------------------------------ girdiler
static func _girdi(matcher: String) -> Dictionary:
	return {"matcher": matcher, "hooks": [{"type": "command", "command": KOMUT, "shell": "powershell", "async": true, "timeout": 10}]}


static func _bizim_mi(h) -> bool:
	return h is Dictionary and String((h as Dictionary).get("command", "")).find(ISARET) >= 0


## Ağaçtaki tam sayı değerli float'ları int'e çevirir (Godot JSON sayıları float okur; 30 -> "30", "30.0" değil).
static func tamsayi_duzelt(v):
	if v is Dictionary:
		var d: Dictionary = v
		for k in d.keys():
			d[k] = tamsayi_duzelt(d[k])
		return d
	if v is Array:
		var a: Array = v
		for i in a.size():
			a[i] = tamsayi_duzelt(a[i])
		return a
	if v is float and is_finite(v) and v == floorf(v) and absf(v) < 9.0e15:
		return int(v)
	return v


## Ham bayt -> {veri, hata}. BOM atılır; kök sözlük değilse ya da ayrıştırılamazsa hata. Boş dosya = {} (yeni).
static func _ayristir(bayt: PackedByteArray) -> Dictionary:
	var metin := bayt.get_string_from_utf8()
	if metin.begins_with("﻿"):
		metin = metin.substr(1)
	if metin.strip_edges() == "":
		return {"veri": {}, "hata": ""}
	var j := JSON.new()
	if j.parse(metin) != OK:
		return {"veri": null, "hata": Dil.t("Ayar dosyası geçerli JSON değil (satır %d); dokunulmadı.") % j.get_error_line()}
	if not (j.data is Dictionary):
		return {"veri": null, "hata": Dil.t("Ayar dosyasının kökü bir nesne değil; dokunulmadı.")}
	return {"veri": tamsayi_duzelt(j.data), "hata": ""}


static func _bizim_var(veri: Dictionary) -> bool:
	var hooks = veri.get("hooks", null)
	if not (hooks is Dictionary):
		return false
	for olay in (hooks as Dictionary).values():
		if not (olay is Array):
			continue
		for g in olay:
			if g is Dictionary:
				for h in (g as Dictionary).get("hooks", []):
					if _bizim_mi(h):
						return true
	return false


static func _ekle(veri: Dictionary) -> void:
	if _bizim_var(veri):
		return
	if not (veri.get("hooks", null) is Dictionary):
		veri["hooks"] = {}
	var hooks: Dictionary = veri["hooks"]
	for g in GIRDILER:
		if not (hooks.get(g[0], null) is Array):
			hooks[g[0]] = []
		(hooks[g[0]] as Array).append(_girdi(g[1]))


## Yalnız işaretli girdileri çıkarır; boşalan matcher grubu, olay dizisi ve hooks kaldırılır.
static func _cikar(veri: Dictionary) -> void:
	var hooks = veri.get("hooks", null)
	if not (hooks is Dictionary):
		return
	var hd: Dictionary = hooks
	for olay in hd.keys():
		var arr = hd[olay]
		if not (arr is Array):
			continue
		var yeni: Array = []
		for g in arr:
			if g is Dictionary and (g as Dictionary).get("hooks", null) is Array:
				var kalan: Array = []
				var silindi := false
				for h in (g as Dictionary)["hooks"]:
					if _bizim_mi(h):
						silindi = true
					else:
						kalan.append(h)
				if silindi:
					if kalan.is_empty():
						continue
					(g as Dictionary)["hooks"] = kalan
			yeni.append(g)
		if yeni.is_empty():
			hd.erase(olay)
		else:
			hd[olay] = yeni
	if hd.is_empty():
		veri.erase("hooks")


static func _metin(veri: Dictionary) -> String:
	return JSON.stringify(veri, "  ", false) + "\n"


static func _eklenecek_metin() -> String:
	var v := {"hooks": {}}
	_ekle(v)
	return JSON.stringify(v, "  ", false)


static func _yaz_bayt(yol: String, bayt: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bayt)
	f.close()
	return true


static func _sil_klasor(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)


static func _meta_oku() -> Dictionary:
	var p := yedek_klasoru() + "/meta.json"
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## settings.json'da işaretli girdi var mı (ayrı bayrak dosyası yok).
static func acik_mi() -> bool:
	if OS.get_environment("OFIS_TEST") == "1" and OS.get_environment("OFIS_HOOK_SETTINGS") == "":
		return false
	if not desteklenir() and OS.get_environment("OFIS_HOOK_SETTINGS") == "":
		return false
	var yol := ayar_yolu()
	if not FileAccess.file_exists(yol):
		return false
	return FileAccess.get_file_as_string(yol).find(ISARET) >= 0


# ------------------------------------------------------------------ önizleme
## {yol, simdi_var, eklenecek_metin, hata}
static func onizle_ac() -> Dictionary:
	var yol := ayar_yolu()
	var r := {"yol": yol, "simdi_var": FileAccess.file_exists(yol), "eklenecek_metin": _eklenecek_metin(), "hata": ""}
	if bool(r["simdi_var"]):
		r["hata"] = String(_ayristir(FileAccess.get_file_as_bytes(yol))["hata"])
	return r


## {yol, simdi_var, eklenecek_metin (çıkarılacak girdiler), hata, geri_yukle (bayt bayt yedek mi)}
static func onizle_kapat() -> Dictionary:
	var yol := ayar_yolu()
	var var_ := FileAccess.file_exists(yol)
	var r := {"yol": yol, "simdi_var": var_, "eklenecek_metin": _eklenecek_metin(), "hata": "", "geri_yukle": false}
	if var_:
		r["hata"] = String(_ayristir(FileAccess.get_file_as_bytes(yol))["hata"])
		var m := _meta_oku()
		var esit := not m.is_empty() and String(m.get("yazilan_sha256", "x")) == FileAccess.get_sha256(yol)
		r["geri_yukle"] = esit and (not bool(m.get("vardi", true)) or FileAccess.file_exists(yedek_klasoru() + "/yedek.json"))
	return r


# ------------------------------------------------------------------ aç / kapat
## Başarıda "", hatada hata metni (dosyaya dokunulmaz).
static func ac() -> String:
	var h := _yazma_hatasi()
	if h != "":
		return h
	var yol := ayar_yolu()
	var vardi := FileAccess.file_exists(yol)
	var ham := PackedByteArray()
	var veri: Dictionary = {}
	if vardi:
		ham = FileAccess.get_file_as_bytes(yol)
		var a := _ayristir(ham)
		if String(a["hata"]) != "":
			return String(a["hata"])
		veri = a["veri"]
	if vardi and _bizim_var(veri):
		DirAccess.make_dir_recursive_absolute(klasor())   # zaten açık: idempotent (yedeğe dokunma)
		return ""
	var yk := yedek_klasoru()
	DirAccess.make_dir_recursive_absolute(yk)
	if not _yaz_bayt(yk + "/yedek.json", ham):
		return Dil.t("Yedek yazılamadı; ayar dosyasına dokunulmadı.")
	_ekle(veri)
	var yazilan := _metin(veri).to_utf8_buffer()
	if not _yaz_bayt(yol, yazilan):
		return Dil.t("Ayar dosyası yazılamadı.")
	var meta := {"vardi": vardi, "yazilan_sha256": FileAccess.get_sha256(yol)}
	_yaz_bayt(yk + "/meta.json", JSON.stringify(meta).to_utf8_buffer())
	if klasor() != "":
		DirAccess.make_dir_recursive_absolute(klasor())
	return ""


static func kapat() -> String:
	var h := _yazma_hatasi()
	if h != "":
		return h
	var yol := ayar_yolu()
	var yk := yedek_klasoru()
	if FileAccess.file_exists(yol):
		var m := _meta_oku()
		var sha := FileAccess.get_sha256(yol)
		if not m.is_empty() and String(m.get("yazilan_sha256", "")) == sha and (not bool(m.get("vardi", true)) or FileAccess.file_exists(yk + "/yedek.json")):
			if bool(m.get("vardi", true)):
				if not _yaz_bayt(yol, FileAccess.get_file_as_bytes(yk + "/yedek.json")):
					return Dil.t("Ayar dosyası geri yazılamadı.")
			else:
				DirAccess.remove_absolute(yol)
		else:
			var a := _ayristir(FileAccess.get_file_as_bytes(yol))
			if String(a["hata"]) != "":
				return String(a["hata"])
			var veri: Dictionary = a["veri"]
			_cikar(veri)
			if not _yaz_bayt(yol, _metin(veri).to_utf8_buffer()):
				return Dil.t("Ayar dosyası yazılamadı.")
	_sil_klasor(yk)
	if klasor() != "":
		_sil_klasor(klasor())
	return ""


# ------------------------------------------------------------------ okuma
static func _tek_satir(s: String, en := 80) -> String:
	var t := s.replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges()
	while t.find("  ") >= 0:
		t = t.replace("  ", " ")
	if t.length() > en:
		t = t.substr(0, en - 3) + "..."
	return t


static func _ozet(d: Dictionary) -> String:
	if String(d.get("hook_event_name", "")) == "Notification":
		return _tek_satir(String(d.get("message", "")))
	var ti = d.get("tool_input", {})
	if ti is Dictionary:
		for k in ["description", "command", "file_path", "url"]:
			var s := String((ti as Dictionary).get(k, "")).strip_edges()
			if s != "":
				return _tek_satir(s)
	return _tek_satir(String(d.get("message", "")))


## Biriktirme klasöründeki *.json dosyalarını okur ve SİLER. simdi: unix saniye (test için ayarlanabilir).
## Dönen: [{sid, olay, arac, ozet, ts, cwd}] (zaman sırasında).
func oku(simdi: float) -> Array:
	var kl := klasor()
	if kl == "":
		return []
	var da := DirAccess.open(kl)
	if da == null:
		return []
	var izin: Array = []
	var bildirim: Array = []
	var n := 0
	for ad in da.get_files():
		if not ad.ends_with(".json"):
			continue
		n += 1
		if n > 40:
			break
		var yol := kl + "/" + ad
		var mt := float(FileAccess.get_modified_time(yol))
		var yas := simdi - mt
		if yas > ESKI_SN:
			da.remove(ad)
			continue
		var ham := FileAccess.get_file_as_string(yol)
		var j := JSON.new()
		var tamam := ham.strip_edges() != "" and j.parse(ham) == OK and j.data is Dictionary
		if not tamam:
			if yas >= BOZUK_BEKLE_SN:
				bozuk += 1
				da.remove(ad)
			continue
		da.remove(ad)
		var d: Dictionary = j.data
		var e := {"sid": String(d.get("session_id", "")), "olay": String(d.get("hook_event_name", "")), "arac": String(d.get("tool_name", "")),
			"ozet": _ozet(d), "ts": mt, "cwd": String(d.get("cwd", ""))}
		if e["olay"] == "PermissionRequest":
			izin.append(e)
		elif e["olay"] == "Notification":
			bildirim.append(e)
	izin.sort_custom(func(a, b): return a["ts"] < b["ts"])
	bildirim.sort_custom(func(a, b): return a["ts"] < b["ts"])
	var cikti: Array = []
	for e in izin:
		var s: Dictionary = _son.get(e["sid"], {})
		if not s.is_empty() and s["olay"] == "Notification" and not bool(s["tuketildi"]) and absf(float(e["ts"]) - float(s["ts"])) <= BIRLES_SN:
			s["tuketildi"] = true   # Notification önce gelmişti: aynı istem, ayrıntılı olan değil -> tek olay
			continue
		_son[e["sid"]] = {"olay": "PermissionRequest", "ts": e["ts"], "tuketildi": false}
		cikti.append(e)
	for e in bildirim:
		var s: Dictionary = _son.get(e["sid"], {})
		if not s.is_empty() and s["olay"] == "PermissionRequest" and not bool(s["tuketildi"]) and absf(float(e["ts"]) - float(s["ts"])) <= BIRLES_SN:
			s["tuketildi"] = true
			continue
		_son[e["sid"]] = {"olay": "Notification", "ts": e["ts"], "tuketildi": false}
		cikti.append(e)
	cikti.sort_custom(func(a, b): return a["ts"] < b["ts"])
	if _son.size() > 100:
		_son.clear()
	return cikti
