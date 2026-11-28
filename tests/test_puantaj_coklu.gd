extends SceneTree
## Çok sağlayıcılı Puantaj entegrasyonu.

const C := preload("res://scripts/coklu_okuyucu.gd")
const P := preload("res://scripts/puantaj.gd")
const SIMDI := 1795780800.0  ## 2026-11-27T12:00:00Z

var hata := 0
var eski_ayar := ""
var eski_kaynaklar := ""
var eski_codex := ""
var eski_antigravity := ""


func _init() -> void:
	eski_ayar = AyarKaynak.kullanici_yolu
	eski_kaynaklar = OS.get_environment("OFIS_SAGLAYICILAR")
	eski_codex = OS.get_environment("OFIS_CODEX_KOK")
	eski_antigravity = OS.get_environment("OFIS_ANTIGRAVITY_METADATA")
	var test_kok := ProjectSettings.globalize_path("user://puantaj_coklu_test")
	_sil(test_kok)
	DirAccess.make_dir_recursive_absolute(test_kok)
	AyarKaynak.kullanici_yolu = test_kok + "/ayar.json"
	OS.set_environment("OFIS_SAGLAYICILAR", "codex,antigravity")
	OS.set_environment("OFIS_CODEX_KOK", "res://tests/fixtures/codex")
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", "res://tests/fixtures/antigravity/conversation_metadata.json")

	var c := C.new(test_kok + "/yok")
	var veri := c.tara(SIMDI)
	esit("iki sağlayıcıdan katlar", not veri["floors"].is_empty(), true)
	var p := P.new("", test_kok + "/puantaj", AyarKaynak.kullanici_yolu, c)
	p.simdi_sn = SIMDI
	p.tara_senkron()
	esit("Codex ana kaydı", p._dosyalar.has("codex:parent-001"), true)
	esit("Codex işçi kaydı", p._dosyalar.has("codex:child-001"), true)
	esit("Antigravity kaydı", p._dosyalar.has("antigravity:active-001"), true)
	var sc := p._sirket_coz()
	esit("Codex şirketi", sc["codex:parent-001"], "codex-project")
	esit("Antigravity şirketi", sc["antigravity:active-001"], "Overtime Studio")
	esit("Antigravity tahmini işareti", p._dosyalar["antigravity:active-001"]["tahmini"], true)
	var gun := p.bugun()
	esit("Codex süresi ekip toplamına girdi", int(gun["ekip_sn"]) > 0, true)
	esit("Codex insan mesajı sen süresine girdi", int(gun["mesaj"]) >= 1, true)
	esit("Codex tur sayısı", int(gun["gorev"]["tur"]) >= 1, true)
	var onceki_codex := ""
	for a in c.adaptorler:
		if String(a.get("kod")) == "codex":
			onceki_codex = a.kok
			a.kok = test_kok + "/gecici-kayip"
	var kayitlar := c.puantaj_kayitlari(SIMDI + 1.0)
	var codex_korundu := false
	for item in kayitlar:
		if String(item["anahtar"]) == "codex:parent-001":
			codex_korundu = true
	esit("geçici kaynak hatası Puantaj kaydını silmez", codex_korundu, true)
	for a in c.adaptorler:
		if String(a.get("kod")) == "codex":
			a.kok = onceki_codex
	p.kapat()
	c.kapat()

	AyarKaynak.kullanici_yolu = eski_ayar
	OS.set_environment("OFIS_SAGLAYICILAR", eski_kaynaklar)
	OS.set_environment("OFIS_CODEX_KOK", eski_codex)
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", eski_antigravity)
	_sil(test_kok)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for alt in da.get_directories():
		_sil(yol.trim_suffix("/") + "/" + alt)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)
