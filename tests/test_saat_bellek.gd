extends SceneTree
## v10.7.1 — saat geçişinde bellek (headless). godot --headless --path . --script res://tests/test_saat_bellek.gd
## 8 saatlik ölçümde şafakta Private doğrusal artıyordu: her dakika plaza yeniden kuruluyor, gece oranı her dakika değiştiği için
## Modeller._mats'e yeni karartılmış malzemeler ekleniyordu. Bu test sahte saatle 24 saati dakika dakika iki kez geçer.

var hata := 0
var say := 0

func _kontrol(ad: String, ok: bool) -> void:
	say += 1
	if not ok:
		hata += 1
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "HATA")

func _initialize() -> void:
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	var veri: Dictionary = JSON.parse_string(f.get_as_text())
	var app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await create_timer(1.0).timeout
	app.veri_kaynagi = func() -> Dictionary: return veri.duplicate(true)
	app.veri_ver(veri.duplicate(true))
	await create_timer(0.5).timeout
	var pz = app._plaza
	_kontrol("plaza sahnesi kurulu (sv var)", pz != null and pz.sv != null)
	if pz == null or pz.sv == null:
		_bitir()
		return
	# saf işlev: yuvarlama
	_kontrol("gece_adimli 0,05 adımlı (6:00 -> %.3f)" % Modeller.gece_adimli(6.0), is_equal_approx(fmod(Modeller.gece_adimli(6.0) / Modeller.GECE_ADIM, 1.0), 0.0) or is_equal_approx(fmod(Modeller.gece_adimli(6.0) / Modeller.GECE_ADIM, 1.0), 1.0))
	_kontrol("gece_adimli gündüz 0, gece 1", Modeller.gece_adimli(13.0) == 0.0 and Modeller.gece_adimli(23.0) == 1.0)
	# 1. gün: 00:00'dan 24:00'a dakika dakika
	var k0: int = pz.kur_say
	var m0: int = Modeller._mats.size()
	for dk in 24 * 60:
		app.saat_degistir(float(dk) / 60.0)
	var kur1: int = pz.kur_say - k0
	var m1: int = Modeller._mats.size()
	print("1. gün: kurulum %d, malzeme %d -> %d" % [kur1, m0, m1])
	# eski davranışta 1.440 kurulum; şimdi 10 dk dilim (144) + gece adımları (şafak/akşamüstü ~40) civarı
	_kontrol("1. gün kurulum sayısı sınırlı (%d ≤ 200; eskisi 1.440)" % kur1, kur1 <= 200 and kur1 >= 100)
	# 2. gün: aynı geçiş yeni malzeme eklememeli (önbellek sınırlı karartma seviyelerinde doymuş)
	for dk in 24 * 60:
		app.saat_degistir(float(dk) / 60.0)
	var m2: int = Modeller._mats.size()
	print("2. gün: malzeme %d -> %d" % [m1, m2])
	_kontrol("2. gün yeni malzeme yok (%d -> %d)" % [m1, m2], m2 == m1)
	_kontrol("malzeme önbelleği sınır altında (%d < %d)" % [m2, Modeller.MAT_SINIR], m2 < Modeller.MAT_SINIR)
	# aynı dilim içinde saat değişince yeniden kurulmaz
	app.saat_degistir(14.0)
	var k3: int = pz.kur_say
	app.saat_degistir(14.0 + 1.0 / 60.0)
	app.saat_degistir(14.0 + 5.0 / 60.0)
	_kontrol("aynı 10 dk dilimde yeniden kurulum yok", pz.kur_say == k3)
	app.saat_degistir(14.0 + 11.0 / 60.0)
	_kontrol("yeni dilimde yeniden kurulur (gök güncel)", pz.kur_say == k3 + 1)
	_bitir()

func _bitir() -> void:
	print("SONUC: %d kontrol, %d basarisiz" % [say, hata])
	quit(1 if hata > 0 else 0)
