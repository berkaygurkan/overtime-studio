class_name OturumAdaptor
extends RefCounted
## Sağlayıcıların ortak sözleşmesi. Her adaptör normalize müdür/işçi sözlükleri ve
## Puantaj'ın kullandığı ham zaman kayıtlarını üretir. Kaynak dosyalarına asla yazmaz.

const GUNLUK_PENCERE := 30.0 * 86400.0
const MUDUR_BOSTA := 30.0 * 60.0
const MUDUR_UZAK := 6.0 * 3600.0
## ISCI_UYUKLUYOR sabiti OturumAdaptor altında tanımlı değil; sağlayıcılar 5 dk değerini kullanır.

var etkin := true
var hata := ""
static var tz_sn := 0.0                ## Puantaj yerel saat dilimi; sınıf döngüsü olmaması için burada tutulur.
var _kayitlar: Dictionary = {}          ## native_id -> Puantaj kaydı
var _taranmis := false


func tara(_simdi: float) -> Array:
	return []


func puantaj_kayitlari() -> Array:
	var out: Array = []
	for anahtar in _kayitlar:
		out.append({"anahtar": anahtar, "kayit": _kayitlar[anahtar]})
	return out


func kapat() -> void:
	pass


static func gorunen_ad(kod: String) -> String:
	match kod:
		"claude":
			return "Claude Code"
		"codex":
			return "Codex"
		"opencode":
			return "OpenCode"
		"antigravity":
			return "Antigravity"
	return String(kod)


static func yeni_mudur(native_id: String, provider: String, cwd: String, baslik: String, simdi: float) -> Dictionary:
	return {
		"id": provider + ":" + native_id,
		"native_id": native_id,
		"provider": provider,
		"esleme_anahtari": provider + ":" + native_id,
		"title": baslik,
		"state": "idle",
		"last_active": simdi,
		"plan": [],
		"plan_done": 0,
		"plan_total": 0,
		"current_step": "",
		"recap": "",
		"last_text": "",
		"son_mesaj": "",
		"guncel_is": baslik,
		"soru": "",
		"surum": "",
		"last_tool": "",
		"tur_bitti": true,
		"son_tur_kaynak": "insan",
		"son_tur_wrapup": false,
		"son_tur_soru": "",
		"bekleyen_arac": false,
		"bekleyen_arac_ad": "",
		"bekleyen_arac_ts": 0.0,
		"workers": [],
		"active_skill": "",
		"skills": [],
		"_cwd": cwd,
		"_son_istek": "",
		"hedef": {"acilabilir": false, "cevap_verilebilir": false, "strateji": "none"},
		"durum_guveni": "kesin"
	}


static func yeni_isci(native_id: String, provider: String, tip: String, aciklama: String, simdi: float) -> Dictionary:
	return {
		"id": provider + ":" + native_id,
		"native_id": native_id,
		"provider": provider,
		"type": tip,
		"desc": aciklama,
		"model": "",
		"state": "working",
		"started": simdi,
		"last_active": simdi,
		"tool_count": 0,
		"last_tool": "",
		"active_skill": "",
		"skills": []
	}


static func metin_icerik(icerik) -> String:
	if icerik is String:
		return String(icerik)
	if not (icerik is Array):
		return ""
	var parcalar: Array[String] = []
	for p in icerik:
		if p is String:
			parcalar.append(String(p))
		elif p is Dictionary:
			var t := String(p.get("text", p.get("content", "")))
			if t == "" and p.get("type") in ["input_text", "output_text", "text"]:
				t = String(p.get("text", ""))
			if t != "":
				parcalar.append(t)
	return "\n".join(parcalar)


static func tamsayi(deger) -> int:
	if deger is int:
		return int(deger)
	if deger is float:
		return int(deger)
	if deger is String:
		if deger.is_valid_int():
			return int(deger)
		if deger.is_valid_float():
			return int(float(deger))
	return 0


static func zaman(deger, varsayilan := 0.0) -> float:
	if deger is float or deger is int:
		var n := float(deger)
		# OpenCode ve bazı sağlayıcılar milisaniye kullanır.
		if n > 100000000000.0:
			n /= 1000.0
		return n
	var s := String(deger)
	if s == "":
		return varsayilan
	return Okuyucu.iso_sn(s)


## Farklı sağlayıcıların araç adlarını ortak Overtime adlarına normalleştirir.
static func arac_norm(ad: String) -> String:
	var a := ad.strip_edges()
	if a == "":
		return ""
	match a.to_lower():
		"bash", "shell", "shell_command", "run_command", "local_shell_call", "exec", "powershell":
			return "Bash"
		"read", "read_file", "view_file", "view_file_outline", "view_code_item":
			return "Read"
		"write", "write_file", "write_to_file":
			return "Write"
		"edit", "edit_file", "replace_file_content", "multi_replace_file_content", "multiedit", "notebookedit", "apply_patch":
			return "Edit"
		"grep", "grep_search":
			return "Grep"
		"glob", "find_by_name", "list_dir":
			return "Glob"
		"websearch", "web_search", "search_web", "web_search_call":
			return "WebSearch"
		"webfetch", "web_fetch", "read_url_content":
			return "WebFetch"
		"skill":
			return "Skill"
		"agent", "task", "subagent", "invoke_subagent", "send_message":
			return "Agent"
	return a


## Skill dosya yolundan (.../skills/<ad>/SKILL.md) skill adını çıkarır.
static func skill_yoldan(yol: String) -> String:
	var s := yol.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	if not s.to_lower().ends_with("/skill.md"):
		return ""
	var parcalar := s.split("/", false)
	if parcalar.size() < 2:
		return ""
	var ad := String(parcalar[parcalar.size() - 2]).strip_edges()
	return ad if ad != "" and not ad.to_lower().begins_with("skill") else ""


static func skill_ekle(d: Dictionary, ad: String) -> void:
	var temiz := ad.strip_edges().trim_prefix("\"").trim_suffix("\"").trim_suffix(":")
	if temiz == "" or temiz.length() > 48:
		return
	d["active_skill"] = temiz
	var liste: Array = d.get("skills", []) if d.get("skills") is Array else []
	if temiz in liste:
		liste.erase(temiz)
	liste.append(temiz)
	if liste.size() > 8:
		liste = liste.slice(liste.size() - 8)
	d["skills"] = liste


static func kisalt(metin: String, n: int) -> String:
	var t := Yazi.duz(String(metin).strip_edges())
	return Okuyucu._kisalt(t, n)


static func komut_coz(komut: String, adaylar: Array = []) -> String:
	if komut != "" and (komut.contains("/") or FileAccess.file_exists(komut)):
		if not FileAccess.file_exists(komut):
			return ""
		if komut.begins_with("res://") or komut.begins_with("user://"):
			return ProjectSettings.globalize_path(komut)
		if not (komut.begins_with("/") or (komut.length() >= 2 and komut[1] == ":")):
			return ProjectSettings.globalize_path("res://").path_join(komut).simplify_path()
		return komut.simplify_path()
	var path := OS.get_environment("PATH")
	var ayrac := ";" if OS.get_name() == "Windows" else ":"
	for dizin in path.split(ayrac):
		var p := String(dizin).trim_suffix("/") + "/" + komut
		if FileAccess.file_exists(p):
			return p if p.begins_with("/") or (p.length() >= 2 and p[1] == ":") else ProjectSettings.globalize_path("res://").path_join(p).simplify_path()
		if OS.get_name() == "Windows" and not komut.to_lower().ends_with(".exe"):
			var exe := p + ".exe"
			if FileAccess.file_exists(exe):
				return exe
	for p in adaylar:
		if FileAccess.file_exists(String(p)):
			return String(p)
	return ""


static func masaustu_uygulama_var(app_adlari: Array) -> bool:
	var ev := PlatformYol.ev()
	for ad in app_adlari:
		var s := String(ad)
		if DirAccess.dir_exists_absolute("/Applications/" + s):
			return true
		if ev != "" and DirAccess.dir_exists_absolute(ev + "/Applications/" + s):
			return true
	return false


static func cli_hedef(provider: String, native_id: String, cwd: String, komut: String, args: Array) -> Dictionary:
	var acik := komut != ""
	return {
		"acilabilir": acik,
		"cevap_verilebilir": acik,
		"strateji": provider + "_cli",
		"komut": komut,
		"args": args,
		"native_id": native_id,
		"cwd": cwd,
		"otomatik_yapistir": false
	}


static func sirket_coz(okuyucu: Okuyucu, id: String, baslik: String, ilk: String, son: String, cwd: String, guncel := "") -> String:
	var s := okuyucu.sirket_icerik({"id": id, "baslik": baslik, "son_istek": son, "guncel_is": guncel, "ilk_istek": ilk, "proje": cwd})
	if s != "":
		return String(s)
	return okuyucu._kat_adi(cwd)


# ---------------------------------------------------------------- Puantaj kaydı

static func kayit_yeni(tip: String, pdir: String, esik_sn: float) -> Dictionary:
	return {"t": tip, "pdir": pdir, "boyut": 0, "ofset": 0, "ts_min": 0.0, "ts_son": 0.0, "sayac": {},
		"acik": -1.0, "sg_bas": -1.0, "sg_son": -1.0, "bek": false, "esik": esik_sn, "tur": [], "mesaj": [], "plan": [],
		"baslik": "", "son_istek": "", "ilk_istek": "", "guncel": "", "cwd": "", "sirket": "",
		"ana": "", "agent": "", "desc": "", "bitti": false, "meta_mt": 0.0, "saglayici": true}


static func kayit_zaman(r: Dictionary, ts: float) -> void:
	if ts <= 0.0:
		return
	r["ts_son"] = maxf(float(r["ts_son"]), ts)
	if float(r["ts_min"]) <= 0.0 or ts < float(r["ts_min"]):
		r["ts_min"] = ts


static func kayit_seg_basla(r: Dictionary, ts: float) -> void:
	r["sg_bas"] = ts
	r["sg_son"] = ts
	r["bek"] = false


static func kayit_seg_kapat(r: Dictionary) -> void:
	if float(r["sg_bas"]) >= 0.0 and float(r["sg_son"]) > float(r["sg_bas"]):
		(r["tur"] as Array).append([float(r["sg_bas"]), float(r["sg_son"])])
	r["sg_bas"] = -1.0
	r["sg_son"] = -1.0


static func kayit_seg_uzat(r: Dictionary, ts: float) -> void:
	if float(r["sg_bas"]) < 0.0:
		kayit_seg_basla(r, ts)
		return
	var son := float(r["sg_son"])
	if ts <= son:
		return
	var uzun := bool(r["bek"])
	var lim := 3600.0 if uzun else float(r["esik"])
	if ts - son < lim:
		r["sg_son"] = ts
	else:
		if uzun:
			r["sg_son"] = son + 3600.0
		kayit_seg_kapat(r)
		kayit_seg_basla(r, ts)


static func kayit_sayac(r: Dictionary, ts: float) -> Dictionary:
	var sy: Dictionary = r["sayac"]
	var d := Time.get_date_string_from_unix_time(int(ts + tz_sn))
	if not sy.has(d):
		sy[d] = {"arac": 0, "araclar": {}, "adim": 0, "tur": 0}
	return sy[d]


static func kayit_arac(r: Dictionary, ts: float, ad: String) -> void:
	if ad == "":
		return
	var c := kayit_sayac(r, ts)
	c["arac"] = int(c["arac"]) + 1
	var al: Dictionary = c["araclar"]
	al[ad] = int(al.get(ad, 0)) + 1
	r["bek"] = true


static func kayit_mesaj(r: Dictionary, ts: float, rol: String, metin: String, tur_bitti := false, arac := "", cagri_mi := false, sonuc_mu := false, kaynak := "insan") -> void:
	if ts <= 0.0:
		return
	kayit_zaman(r, ts)
	var isci := String(r["t"]) == "i"
	if rol == "user":
		if sonuc_mu:
			kayit_seg_uzat(r, ts)
			r["bek"] = false
			return
		if not isci and kaynak == "insan":
			if String(r["ilk_istek"]) == "":
				r["ilk_istek"] = kisalt(metin, 400)
			(r["mesaj"] as Array).append(ts)
			r["guncel"] = ""
			kayit_seg_kapat(r)
			r["acik"] = ts
			kayit_seg_basla(r, ts)
		else:
			kayit_seg_uzat(r, ts)
		return
	if rol == "assistant":
		kayit_seg_uzat(r, ts)
		if cagri_mi and arac != "":
			kayit_arac(r, ts, arac)
		if tur_bitti:
			kayit_seg_kapat(r)
			r["acik"] = -1.0
			if not isci:
				kayit_sayac(r, ts)["tur"] = int(kayit_sayac(r, ts)["tur"]) + 1


static func kayit_bitir(r: Dictionary, ts: float) -> void:
	kayit_zaman(r, ts)
	kayit_seg_uzat(r, ts)
	kayit_seg_kapat(r)
	r["acik"] = -1.0
	r["bitti"] = true


static func kayit_imza(r: Dictionary) -> int:
	return JSON.stringify(r).hash()
