class_name ProjeKimlik
extends RefCounted
## v9.2 A1: otomatik proje adı. Şirketin proje klasöründen (YALNIZ OKUR, klasöre asla yazmaz) görünen adı okur:
##   1) project.godot -> config/name   2) CLAUDE.md ilk "# " başlığı, yalnız "(eski ... adı" kalıbı varsa   3) package.json -> displayName (name DEĞİL).
## Uygulama kuralı (`ad_uygun`): bulunan ad geçerli şirket adından farklı VE biri ötekini (büyük/küçük harf duyarsız) içermiyorsa yeniden adlandırılır.
## Klasör başına 5 dk önbellek (üç dosyanın mtime imzası değişirse hemen yeniden okunur). Okuyucu `katlari_kur` içinde çağırır.

const ONBELLEK_SN := 300.0
const DOSYALAR := ["project.godot", "CLAUDE.md", "package.json"]

static var _onb: Dictionary = {}     ## klasör -> {t, imza, sonuc}
static var okuma_sayaci := 0         ## test: diskten gerçek okuma sayısı
static var sahte_simdi := -1.0       ## test kancası (sn); <0 ise gerçek saat


static func _simdi() -> float:
	return sahte_simdi if sahte_simdi >= 0.0 else Time.get_unix_time_from_system()


## Klasör gerçek bir mutlak yol mu (transcript klasör adı "C--Users-..." değil).
static func gercek_yol_mu(yol: String) -> bool:
	var y := yol.replace("\\", "/")
	return y.length() > 2 and ((y[1] == ":" and y[2] == "/") or y.begins_with("/"))


## {"ad": String, "kaynak": "project.godot"|"CLAUDE.md"|"package.json"|""}.
static func ad_oku(klasor: String) -> Dictionary:
	var bos := {"ad": "", "kaynak": ""}
	var k := klasor.replace("\\", "/").trim_suffix("/")
	if not gercek_yol_mu(k):
		return bos
	var simdi := _simdi()
	var imza := _imza(k)
	var o = _onb.get(k)
	if o != null and imza == String(o["imza"]) and simdi - float(o["t"]) < ONBELLEK_SN:
		return o["sonuc"]
	okuma_sayaci += 1
	var sonuc := _oku(k)
	_onb[k] = {"t": simdi, "imza": imza, "sonuc": sonuc}
	return sonuc


static func onbellek_temizle() -> void:
	_onb.clear()


static func _imza(k: String) -> String:
	var s := ""
	for d in DOSYALAR:
		var y: String = k + "/" + d
		s += str(FileAccess.get_modified_time(y)) if FileAccess.file_exists(y) else "-"
		s += "|"
	return s


static func _oku(k: String) -> Dictionary:
	var gd := k + "/project.godot"
	if FileAccess.file_exists(gd):
		var a := godot_adi(FileAccess.get_file_as_string(gd))
		if a != "":
			return {"ad": a, "kaynak": "project.godot"}
	var cm := k + "/CLAUDE.md"
	if FileAccess.file_exists(cm):
		var a2 := claude_md_adi(_bas_oku(cm, 4096))
		if a2 != "":
			return {"ad": a2, "kaynak": "CLAUDE.md"}
	var pj := k + "/package.json"
	if FileAccess.file_exists(pj):
		var a3 := package_adi(FileAccess.get_file_as_string(pj))
		if a3 != "":
			return {"ad": a3, "kaynak": "package.json"}
	return {"ad": "", "kaynak": ""}


static func _bas_oku(yol: String, bayt: int) -> String:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return ""
	var b := f.get_buffer(mini(bayt, f.get_length()))
	f.close()
	return b.get_string_from_utf8()


## project.godot metninden config/name="..." (ilk eşleşme, [application] bölümü dışına bakmaz: anahtar tektir).
static func godot_adi(metin: String) -> String:
	for satir in metin.split("\n"):
		var s := satir.strip_edges()
		if s.begins_with("config/name="):
			var v := s.substr(12).strip_edges()
			if v.begins_with("\"") and v.ends_with("\"") and v.length() >= 2:
				v = v.substr(1, v.length() - 2).replace("\\\"", "\"").replace("\\\\", "\\")
			return _temiz(v)
	return ""


## CLAUDE.md: ilk "# " başlığı YALNIZ "(eski ... adı" kalıbı varsa: "# Chalk & Felt (eski çalışma adı: X) — not" -> "Chalk & Felt".
static func claude_md_adi(metin: String) -> String:
	var n := 0
	for satir in metin.split("\n"):
		n += 1
		if n > 40:
			break
		if not satir.begins_with("# "):
			continue
		var re := RegEx.new()
		re.compile("(?i)^#\\s+(.+?)\\s*[\\(\\[]\\s*(?:eski|formerly|previously|was\\b|ex-)")
		var m := re.search(satir)
		if m == null:
			return ""
		return _temiz(m.get_string(1))
	return ""


## package.json: yalnız displayName (küçük harfli paket adı "name" kat adı olmaz).
static func package_adi(metin: String) -> String:
	var d = JSON.parse_string(metin)
	if d is Dictionary and d.get("displayName") is String:
		return _temiz(String(d["displayName"]))
	return ""


static func _temiz(a: String) -> String:
	var s := a.strip_edges()
	if s.length() < 2 or s.length() > 40 or s.find("\n") >= 0:
		return ""
	return s


## Kural: bulunan ad boş değil, geçerli adla aynı değil ve biri ötekini içermiyor -> yeniden adlandır.
static func ad_uygun(bulunan: String, mevcut: String) -> bool:
	var b := bulunan.strip_edges().to_lower()
	var m := mevcut.strip_edges().to_lower()
	if b == "" or m == "" or b == m:
		return false
	if b.find(m) >= 0 or m.find(b) >= 0:
		return false
	return true
