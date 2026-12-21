extends SceneTree
## Sağlayıcı birleştirme, kimlik, hedef ve bağlam sözleşmesi.

const C := preload("res://scripts/coklu_okuyucu.gd")
const SIMDI := 1795780800.0  ## 2026-11-27T12:00:00Z

var hata := 0
var eski_ayar := ""
var eski_kaynaklar := ""
var eski_codex := ""
var eski_antigravity := ""
var eski_test := ""


func _init() -> void:
	eski_ayar = AyarKaynak.kullanici_yolu
	eski_kaynaklar = OS.get_environment("OFIS_SAGLAYICILAR")
	eski_codex = OS.get_environment("OFIS_CODEX_KOK")
	eski_antigravity = OS.get_environment("OFIS_ANTIGRAVITY_METADATA")
	eski_test = OS.get_environment("OFIS_TEST")
	OS.set_environment("OFIS_TEST", "1")
	var test_kok := ProjectSettings.globalize_path("user://coklu_okuyucu_test")
	_sil(test_kok)
	DirAccess.make_dir_recursive_absolute(test_kok)
	AyarKaynak.kullanici_yolu = test_kok + "/ayar.json"
	OS.set_environment("OFIS_SAGLAYICILAR", "codex,antigravity")
	OS.set_environment("OFIS_CODEX_KOK", "res://tests/fixtures/codex")
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", "res://tests/fixtures/antigravity/conversation_metadata.json")

	var c := C.new(test_kok + "/yok")
	var kodlar: Array = []
	for a in c.adaptorler:
		kodlar.append(String(a.get("kod")))
	esit("etkin adaptörler", kodlar, ["codex", "antigravity"])
	var veri := c.tara(SIMDI)
	esit("hatasız birleştirme", veri.get("hatalar", []), [])
	var kodlayan := _kat(veri, "codex-project")
	var antigravity := _kat(veri, "Overtime Studio")
	esit("Codex katı", not kodlayan.is_empty(), true)
	esit("Antigravity katı", not antigravity.is_empty(), true)
	var parent: Dictionary = _mudur(kodlayan, "codex:parent-001")
	var agy: Dictionary = _mudur(antigravity, "antigravity:active-001")
	esit("Codex müdür", not parent.is_empty(), true)
	esit("Codex işçi", parent.get("workers", []).size(), 1)
	esit("global kimlik", parent["id"], "codex:parent-001")
	esit("kalıcı eşleme anahtarı", parent["esleme_anahtari"], "codex:parent-001")
	esit("Claude hedefiyle çakışmayan strateji", parent["hedef"]["strateji"], "codex_cli")
	esit("bağlam normalize", [parent["baglam"]["token"], parent["baglam"]["pencere"]], [3000, 128000])
	esit("Antigravity müdür", not agy.is_empty(), true)
	esit("Antigravity temel destek", agy["destek"], "temel")
	esit("Antigravity tahmini durum", agy["durum_guveni"], "tahmini")
	esit("Antigravity hedefi", agy["hedef"]["strateji"], "antigravity_cli")
	var kayitlar := c.puantaj_kayitlari(SIMDI)
	esit("Puantaj kaynakları", kayitlar.size() >= 3, true)
	c.kapat()

	AyarKaynak.kullanici_yolu = eski_ayar
	OS.set_environment("OFIS_SAGLAYICILAR", eski_kaynaklar)
	OS.set_environment("OFIS_CODEX_KOK", eski_codex)
	OS.set_environment("OFIS_ANTIGRAVITY_METADATA", eski_antigravity)
	OS.set_environment("OFIS_TEST", eski_test)
	_sil(test_kok)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _kat(veri: Dictionary, ad: String) -> Dictionary:
	for f in veri.get("floors", []):
		if String(f.get("name", "")) == ad:
			return f
	return {}


func _mudur(kat: Dictionary, id: String) -> Dictionary:
	for m in kat.get("managers", []):
		if String(m.get("id", "")) == id:
			return m
	return {}


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for alt in da.get_directories():
		_sil(yol.trim_suffix("/") + "/" + alt)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)
