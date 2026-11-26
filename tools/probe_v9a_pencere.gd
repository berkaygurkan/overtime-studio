extends SceneTree
## v9a: görev çubuğu / alt-tab gizleme sondası (tools/pencere_bayraklari.ps1 çalıştırır; YALNIZ gizli masaüstünde).
## OFIS_PROBE=plaza|serit: ana pencere + (şerit modunda şerit hapı) + bildirim kartı + dönüş hapı aynı anda açık tutulur;
## ps1 bir süre sonra tüm pencerelerin Win32 EXSTYLE'ını (TOOLWINDOW / APPWINDOW / TOPMOST / NOACTIVATE) yazar.
var app: Control

func _initialize() -> void:
	var mod := OS.get_environment("OFIS_PROBE")
	if mod == "":
		mod = "plaza"
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.test_ust_zorla = true   # test modunda da hep üstte bayrağı uygulanır (TOPMOST korunuyor mu görülsün)
	root.add_child(app)
	await create_timer(3.0).timeout
	if mod == "serit":
		app.mod_uygula("serit")
		await create_timer(1.0).timeout
	app.bildir["bekliyor"] = true
	app._bildirim.kal_sn = 25.0
	var m: Dictionary = app._mudur_bul("m2")
	app._olay_dagit(app._olaylar._bilgi("bekliyor", m, app._kat_adi_of("m2"), "m2"))
	app._geri_yol.hap_goster()
	print("PROBE ", mod, " kart=", app._bildirim.pencere != null, " hap=", app._geri_yol.hap_pencere != null)
	await create_timer(30.0).timeout
	quit()
