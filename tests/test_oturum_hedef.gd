extends SceneTree
## Sağlayıcıdan bağımsız oturum aç/cevap hedefleri (headless, dış eylem kapalı).

var app: Control
var hata := 0
var eski_ayar := ""
var test_kok := ""


func _k(ad: String, ok: bool) -> void:
	if not ok:
		hata += 1
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")


func _initialize() -> void:
	OS.set_environment("OFIS_TEST", "1")
	OS.set_environment("OFIS_ORNEK", "1")
	OS.set_environment("OFIS_PUANTAJ", "0")
	OS.set_environment("OFIS_SAGLAYICILAR", "claude")
	test_kok = ProjectSettings.globalize_path("user://oturum_hedef_test")
	_sil(test_kok)
	DirAccess.make_dir_recursive_absolute(test_kok)
	eski_ayar = AyarKaynak.kullanici_yolu
	AyarKaynak.kullanici_yolu = test_kok + "/ayar.json"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await create_timer(0.5).timeout
	var veri := {"now": 1000.0, "floors": [{"key": "Test", "name": "Test", "managers": [
		{"id": "claude-1", "provider": "claude", "title": "Claude", "state": "idle", "last_active": 900.0, "workers": [], "local_id": "local_test"},
		{"id": "codex:abc", "provider": "codex", "native_id": "abc", "title": "Codex", "state": "idle", "last_active": 900.0, "workers": [],
			"hedef": {"acilabilir": true, "cevap_verilebilir": true, "strateji": "codex_cli", "komut": "/bin/echo", "args": ["resume", "abc"], "otomatik_yapistir": false}}
	]}]}
	app.veri_ver(veri)
	_k("Claude hedefi normalize", app.oturum_acilabilir("claude-1"))
	_k("Codex açılabilir", app.oturum_acilabilir("codex:abc"))
	_k("Codex cevaplanabilir", app.cevap_verilebilir("codex:abc"))
	_k("global eşleme anahtarı", app._esleme_anahtari("codex:abc") == "codex:abc")
	var once: int = app.claude_gonder_say
	_k("test oturum açma", app.oturum_ac("codex:abc", "") and app.claude_gonder_say == once + 1)
	_k("testte Terminal açılmadı", app.son_oturum_komut == "")
	app.cevap_ac("codex:abc")
	_k("cevap penceresi açıldı", app._cevap_w != null)
	app.cevap_onayla("merhaba")
	_k("cevap sayacı", app.claude_gonder_say == once + 2)
	_k("cevap metni", app.son_claude_metin == "merhaba")
	_k("cevap penceresi kapandı", app._cevap_w == null)
	app._menu_calistir("isim:" + JSON.stringify(["codex:abc", ""]))
	_k("namespace'lu müdür yeniden adlandırma", app._isim_bolum == "mudur" and app._isim_w != null)
	app.isim_kapat()
	app._kucult()
	_k("küçültüldü durumu", app._kucultuldu and not app.plaza_ekranda())
	app.plazaya_don()
	_k("plazaya dönünce küçültme kalktı", not app._kucultuldu)
	var svg_buf := "<svg viewBox=\"0 0 24 24\" width=\"100%\" height=\"100%\"><circle cx=\"12\" cy=\"12\" r=\"10\"/></svg>".to_utf8_buffer()
	var svg_norm := Logo._svg_hazirla(svg_buf).get_string_from_utf8()
	_k("yüzdeli SVG normalize edildi", not svg_norm.contains("100%") and svg_norm.contains("width=\"128\""))
	app.queue_free()
	AyarKaynak.kullanici_yolu = eski_ayar
	_sil(test_kok)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for alt in da.get_directories():
		_sil(yol.trim_suffix("/") + "/" + alt)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)
