extends SceneTree
## v10a oyun/film profili (headless): OFIS_TEST=1 OFIS_ORNEK=1 $G --headless --path . --script res://tools/test_oyun_profili.gd
## Tam ekran -> bildirim modu (odak çağrısı/onay kartı/hap yok) -> tam ekran bitti -> önceki mod; elle değişiklik profili bırakır;
## ayar kapalıyken geçiş yok; ayar dosyasına profil öncesi mod yazılır.
var app: Control
var sonuc: Array = []

func _k(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _initialize() -> void:
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	root.add_child(app)
	await _bekle(0.8)
	var op: OyunProfili = app.oyun_profili
	_k("profil düğümü var", op != null)
	_k("varsayılan açık", op.acik)
	_k("testte yardımcı başlatılmaz", op.yardimci_pid <= 0)
	_k("başlangıç plaza", app.mod == "plaza")
	var og0: int = app.one_getir_say
	var kart0: int = app._geri_yol.kart_say
	var hap0: int = app._geri_yol.hap_say
	op.durum_ver(true)
	await _bekle(0.3)
	_k("tam ekran -> bildirim", app.mod == "bildirim")
	_k("profil etkin", op.etkin)
	_k("onay kartı yok", app._geri_yol.kart_say == kart0)
	_k("dönüş hapı yok", app._geri_yol.hap_say == hap0)
	_k("kayıt modu plaza", op.kayit_modu(app.mod) == "plaza")
	op.durum_ver(true)
	_k("yinelenen durum geçiş yapmaz", op.gecis_say == 1)
	op.durum_ver(false)
	await _bekle(0.3)
	_k("tam ekran bitti -> plaza", app.mod == "plaza")
	_k("odak çağrısı yok (one_getir_say)", app.one_getir_say == og0)
	# şeritten
	app.mod_uygula("serit")
	await _bekle(0.3)
	var og1: int = app.one_getir_say
	op.durum_ver(true)
	await _bekle(0.3)
	_k("şerit -> bildirim", app.mod == "bildirim")
	op.durum_ver(false)
	await _bekle(0.3)
	_k("bildirim -> şerit geri", app.mod == "serit")
	# elle değişiklik profili bırakır
	op.durum_ver(true)
	await _bekle(0.2)
	app.mod_uygula("plaza")
	await _bekle(0.2)
	_k("elle plaza: profil bıraktı", not op.etkin)
	op.durum_ver(false)
	await _bekle(0.2)
	_k("tam ekran bitince mod değişmez (kullanıcı seçimi)", app.mod == "plaza")
	# kullanıcı zaten bildirimdeyken
	app.mod_uygula("bildirim")
	await _bekle(0.2)
	op.durum_ver(true)
	_k("zaten bildirimde: etkin değil", not op.etkin)
	op.durum_ver(false)
	_k("zaten bildirimde: değişmez", app.mod == "bildirim")
	app.mod_uygula("plaza")
	await _bekle(0.2)
	# ayar kapalı
	op.acik = false
	op.durum_ver(true)
	await _bekle(0.2)
	_k("ayar kapalı: geçiş yok", app.mod == "plaza")
	op.acik = true
	# ayar etkinken kapatılırsa geri döner
	op.durum_ver(false)
	op.durum_ver(true)
	await _bekle(0.2)
	op.ayarla(false)
	await _bekle(0.2)
	_k("ayar kapatılınca önceki moda", app.mod == "plaza" and not op.etkin)
	# v9.6.1: oturum sayacı (kilitlenme düzeltmesi)
	op.acik = true
	app.mod_uygula("plaza")
	await _bekle(0.2)
	op.durum_ver(true, 10)
	await _bekle(0.2)
	_k("oturum 10 -> bildirim", app.mod == "bildirim")
	app.mod_uygula("plaza")   # kullanıcı oyunda plazayı elle açtı
	await _bekle(0.2)
	op.durum_ver(true, 10)
	_k("aynı oturum: elle plaza korunur", app.mod == "plaza")
	op.durum_ver(true, 11)   # oyun yeniden öne geldi (alt-tab dönüşü)
	await _bekle(0.2)
	_k("yeni oturum: profil yeniden devrede (plaza oyunun üstünde kalmaz)", app.mod == "bildirim" and op.etkin)
	op.durum_ver(false, 11)
	await _bekle(0.2)
	_k("çıkış -> önceki mod (plaza)", app.mod == "plaza")
	var og2: int = app.one_getir_say
	for i in 12:   # hızlı gidip gelme
		op.durum_ver(i % 2 == 0, 20 + i)
		await _bekle(0.05)
	await _bekle(0.2)
	_k("hızlı gidip gelme sonrası tutarlı (son durum 0 -> plaza)", app.mod == "plaza" and not op.etkin)
	_k("hızlı gidip gelmede odak çağrısı yok", app.one_getir_say == og2)
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)
