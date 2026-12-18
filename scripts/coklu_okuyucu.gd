class_name CokluOkuyucu
extends RefCounted
## Claude Code, Codex, OpenCode ve Antigravity oturumlarını tek kat modelinde birleştirir.
## Sağlayıcıya özel ayrıştırma adaptörlerde kalır; kat/grup/isim/görünüm sözleşmesi Okuyucu'dadır.

const CodexAdaptor = preload("res://scripts/codex_adaptor.gd")
const OpenCodeAdaptor = preload("res://scripts/opencode_adaptor.gd")
const AntigravityAdaptor = preload("res://scripts/antigravity_adaptor.gd")

var okuyucu: Okuyucu
var adaptorler: Array[OturumAdaptor] = []
var hatalar: Array[String] = []
var _ayar_surum := -1
var _son_tarama := 0.0
var _taranmis := false
var _kilit := Mutex.new()


func _init(kok_yolu: String = "") -> void:
	okuyucu = Okuyucu.new(kok_yolu)
	_kur()


func _kur() -> void:
	for a in adaptorler:
		a.kapat()
	adaptorler.clear()
	_taranmis = false
	var cfg := AyarKaynak.sozluk("oturum_kaynaklari")
	var izinli := OS.get_environment("OFIS_SAGLAYICILAR").split(",", false)
	for i in izinli.size():
		izinli[i] = String(izinli[i]).strip_edges().to_lower()
	var filtre_var := not izinli.is_empty() and not ("" in izinli)
	if filtre_var:
		for kod in ["claude", "codex", "opencode", "antigravity"]:
			if not (kod in izinli):
				cfg.erase(kod)
	for kod in ["claude", "codex", "opencode", "antigravity"]:
		if not cfg.has(kod):
			if filtre_var:
				continue
			cfg[kod] = {"etkin": true}
		var ayar = cfg[kod]
		if ayar is bool:
			ayar = {"etkin": ayar}
		if not (ayar is Dictionary):
			continue
		if not bool(ayar.get("etkin", true)):
			continue
		match kod:
			"codex":
				var codex_a := CodexAdaptor.new(ayar)
				adaptorler.append(codex_a)
			"opencode":
				var opencode_a := OpenCodeAdaptor.new(ayar)
				adaptorler.append(opencode_a)
			"antigravity":
				var antigravity_a := AntigravityAdaptor.new(ayar)
				adaptorler.append(antigravity_a)
	_ayar_surum = AyarKaynak.surum


func yeniden_yukle() -> void:
	okuyucu.yeniden_yukle()
	_kur()


func _claude_etkin_mi() -> bool:
	var env_liste := OS.get_environment("OFIS_SAGLAYICILAR").split(",", false)
	if not env_liste.is_empty() and not ("" in env_liste):
		for i in env_liste.size():
			env_liste[i] = String(env_liste[i]).strip_edges().to_lower()
		return "claude" in env_liste
	var ayar = AyarKaynak.sozluk("oturum_kaynaklari").get("claude", {})
	if ayar is bool:
		return bool(ayar)
	return bool(ayar.get("etkin", true)) if ayar is Dictionary else true


func tara(simdi: float = -1.0) -> Dictionary:
	_kilit.lock()
	var d := _tara_kilitli(simdi)
	_kilit.unlock()
	return d


func _tara_kilitli(simdi: float) -> Dictionary:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	if _ayar_surum != AyarKaynak.surum:
		yeniden_yukle()
	_son_tarama = simdi
	hatalar.clear()
	var claude_etkin := _claude_etkin_mi()
	var oturumlar: Array = []
	if claude_etkin:
		oturumlar = okuyucu.ham_oturumlar(simdi)
		if okuyucu.son_hata != "":
			hatalar.append("Claude Code: " + okuyucu.son_hata)
		for o in oturumlar:
			_claude_hedefi(o["m"])
	for a in adaptorler:
		var liste := a.tara(simdi)
		oturumlar.append_array(liste)
		if a.hata != "":
			hatalar.append(OturumAdaptor.gorunen_ad(String(a.get("kod"))) + ": " + a.hata)
	for o in oturumlar:
		_baglam_tamamla(o["m"])
	var floors := okuyucu.katlari_kur(oturumlar, simdi)
	okuyucu.zincir_uygula(floors)
	var d := {"now": simdi, "floors": floors, "hatalar": hatalar.duplicate(), "saglik": okuyucu.saglik_sonuc(okuyucu._saglik_top)}
	if floors.is_empty() and not hatalar.is_empty():
		d["error"] = hatalar[0]
	return d


func _baglam_tamamla(m: Dictionary) -> void:
	if m.get("baglam") is Dictionary and not (m["baglam"] as Dictionary).is_empty():
		return
	var token := int(m.get("context_tokens", m.get("baglam_token", 0)))
	var pencere := int(m.get("context_window", 0))
	if token <= 0 or pencere <= 0:
		return
	var uyari := int(okuyucu.baglam_ayar.get("uyari", 300000))
	var devir := int(okuyucu.baglam_ayar.get("devir", 400000))
	var seviye := "normal"
	if token >= devir:
		seviye = "devir"
	elif token >= uyari:
		seviye = "uyari"
	m["baglam"] = {"token": token, "pencere": pencere, "oran": clampf(float(token) / float(pencere), 0.0, 1.0), "seviye": seviye}


func _claude_hedefi(m: Dictionary) -> void:
	m["provider"] = "claude"
	m["native_id"] = String(m.get("id", ""))
	m["esleme_anahtari"] = String(m.get("id", "")).substr(0, 8)
	var local := String(m.get("local_id", ""))
	var acik := false
	if local != "":
		var rx := RegEx.new()
		rx.compile("^local_[A-Za-z0-9_-]+$")
		acik = rx.search(local) != null
	m["hedef"] = {
		"acilabilir": acik,
		"cevap_verilebilir": acik,
		"strateji": "claude_desktop" if acik else "none",
		"url": "claude://code/continue?session=" + local if acik else "",
		"otomatik_yapistir": true
	}
	for w in m.get("workers", []):
		w["provider"] = "claude"


func puantaj_kayitlari(simdi: float = -1.0) -> Array:
	_kilit.lock()
	var out := _puantaj_kayitlari_kilitli(simdi)
	_kilit.unlock()
	return out


func _puantaj_kayitlari_kilitli(simdi: float) -> Array:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	if _ayar_surum != AyarKaynak.surum:
		yeniden_yukle()
	var out: Array = []
	hatalar.clear()
	for a in adaptorler:
		if not _taranmis or simdi - _son_tarama > 0.5:
			a.tara(simdi)
		if a.hata != "":
			hatalar.append(OturumAdaptor.gorunen_ad(String(a.get("kod"))) + ": " + a.hata)
		out.append_array(a.puantaj_kayitlari())
	_son_tarama = simdi
	_taranmis = true
	return out


func kapat() -> void:
	_kilit.lock()
	for a in adaptorler:
		a.kapat()
	adaptorler.clear()
	_kilit.unlock()
