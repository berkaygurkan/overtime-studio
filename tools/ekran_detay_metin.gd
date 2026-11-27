extends SceneTree
## v9.5b + v10a (ofis + detay): Yazi.ilk_cumle, parçalı metin yok, işçi görev metni 2 satır + hap çakışmaz, bekleme yaşı, arka plan etiketi, bağlam halkası.
## Gizli masaüstü: powershell -File tools\kilitli_calistir.ps1 -Ornek 1|0 -Betik res://tools/ekran_detay_metin.gd
var app: Control
var sonuc: Array = []
var _guncel: Dictionary
var ornek := true
var on_ek := "v95b_"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kaydet(ad: String) -> void:
	for i in 3:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/%s%s.png" % [on_ek, ad]))
	print("kaydedildi: ", ad)

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append(ok)
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _yazi_var(t: String) -> bool:
	for k in Yazi.kayit:
		if String(k.get("m", "")).find(t) >= 0:
			return true
	return false

func _parcali_var() -> bool:
	## "...: · madde" ya da satır başı "· " gibi madde kalıntısı
	for k in Yazi.kayit:
		var m := String(k.get("m", ""))
		if m.find(": ·") >= 0 or m.begins_with("· ") or m.find("):·") >= 0:
			print("  PARCALI: ", m)
			return true
	return false

func _ciz_bekle() -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	var ofis_gorunur: bool = app._ofis.visible
	if app.gorunum == "detay":   # arkada görünen ofis kaydı karıştırmasın: ölçüm sırasında gizle
		app._ofis.visible = false
		app._detay.queue_redraw()
		app._detay._ic.queue_redraw()
	else:
		app._ofis.queue_redraw()
		if app._ofis._ovr:
			app._ofis._ovr.queue_redraw()
		if app._ofis._liste:
			app._ofis._liste.queue_redraw()
	await _bekle(0.5)
	app._ofis.visible = ofis_gorunur
	Yazi.kayit_acik = false

func _ilk_cumle_birim() -> void:
	print("== Yazi.ilk_cumle birim")
	var madde := "Üç incelemeci çalışıyor (üçü de Sonnet):\n- Test uzmanı (test dosyalarını tarıyor)\n- Görsel sanatçı\n- Araştırmacı"
	_kontrol("ilk_cumle: madde listeli recap (iki nokta + satır başı maddeler) -> giriş cümlesi", Yazi.ilk_cumle(madde) == "Üç incelemeci çalışıyor (üçü de Sonnet)")
	var duz_hali := Yazi.duz(madde)   # zaten duz'dan geçmiş: " · " birleşik
	_kontrol("ilk_cumle: duz'dan geçmiş birleşik '·' parçalar gösterilmez ('%s')" % Yazi.ilk_cumle(duz_hali), Yazi.ilk_cumle(duz_hali) == "Üç incelemeci çalışıyor (üçü de Sonnet)")
	_kontrol("ilk_cumle: iki noktayla biten cümle (metin sonu)", Yazi.ilk_cumle("Şunları yapıyorum:") == "Şunları yapıyorum")
	_kontrol("ilk_cumle: iki nokta cümle ortasında ise kesmez", Yazi.ilk_cumle("v75 bitti: boss eklendi. Sonra QA.") == "v75 bitti: boss eklendi")
	_kontrol("ilk_cumle: parantez içinde nokta", Yazi.ilk_cumle("Kodu düzelttim (bkz. madde 3. satır) ve test ettim. Sonra bitti.") == "Kodu düzelttim (bkz. madde 3. satır) ve test ettim")
	_kontrol("ilk_cumle: v9.4.4 sürüm noktası", Yazi.ilk_cumle("v9.4.4 yayınlandı ve test edildi. Kalan yok.") == "v9.4.4 yayınlandı ve test edildi")
	_kontrol("ilk_cumle: sürüm sonda 'v9.4.4.' cümle sonu", Yazi.ilk_cumle("Sürüm v9.4.4. Devam.") == "Sürüm v9.4.4")
	_kontrol("ilk_cumle: ünlem/soru", Yazi.ilk_cumle("Hazır mı? Evet!") == "Hazır mı?")
	var uzun := "Bu çok uzun tek bir cümle olarak yazılmış ve hiçbir yerinde nokta olmadan sürüp gidiyor, sonunda ise kesinlikle kısaltılması gerekecek çünkü kartta sığmaz bir türlü"
	var u := Yazi.ilk_cumle(uzun, 60)
	_kontrol("ilk_cumle: çok uzun tek cümle sözcük sınırında '…' ('%s')" % u, u.ends_with("…") and u.length() <= 61 and uzun.begins_with(u.trim_suffix("…")) and not u.trim_suffix("…").ends_with(" "))
	_kontrol("ilk_cumle: sıra numarası '1. Test' cümle sonu sayılmaz", Yazi.ilk_cumle("1. Test uzmanı çalıştı. Bitti.") == "1. Test uzmanı çalıştı")
	_kontrol("ilk_cumle: markdown ve bağlantı temizlenir", Yazi.ilk_cumle("**Bitti**: [rapor](http://x.y) hazır. Son.") == "Bitti: rapor hazır")
	_kontrol("ilk_cumle: boş metin", Yazi.ilk_cumle("") == "")

func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	on_ek = "v95b_" if ornek else "v95bg_"
	_ilk_cumle_birim()
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(1.5)
	if ornek:
		var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
		_guncel = JSON.parse_string(f.get_as_text())
		_ornek_degistir()
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
		app.veri_ver(_guncel.duplicate(true))
		await _bekle(1.5)
		await _ornek_testleri()
	else:
		await _gercek_testleri()
	var kotu := sonuc.count(false)
	print("SONUC: %d kontrol, %d basarisiz" % [sonuc.size(), kotu])
	quit(1 if kotu > 0 else 0)

## Örnek veri: m1'in özeti madde listeli (parçalı metin tuzağı), bir işçinin görevi çok uzun.
func _ornek_degistir() -> void:
	for f in _guncel["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == "m1":
				m["current_step"] = ""
				m["recap"] = "Üç incelemeci çalışıyor (üçü de Sonnet):\n- Test uzmanı (test dosyalarını tarıyor)\n- Görsel sanatçı\n- Araştırmacı"
				m["last_text"] = ""
				m["workers"][0]["desc"] = "Blender'da Baron karakterinin yürüme, koşma ve saldırı animasyonlarını üret, ardından her klibi Godot'a aktarıp önizleme render'ı al ve kemik adlarını denetle"
				m["workers"][1]["desc"] = "v66 denge botu 200 koşu"

func _kat_key_of(mid: String) -> String:
	for f in _guncel["floors"]:
		for m in f["managers"]:
			if String(m["id"]) == mid:
				return String(f["key"])
	return ""

func _ornek_testleri() -> void:
	print("== ofis: Fluff Frenzy")
	app.kat_ac(_kat_key_of("m1"))
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("ofis_fluff")
	_kontrol("ofis: bekleyen satırda 'Seni bekliyor · 15 dk'", _yazi_var(Dil.t("Seni bekliyor · %s") % Bekleme.yas_metni(900.0)))
	_kontrol("ofis: bağlam rozeti '≈312k' (m1)", _yazi_var("≈312k"))
	_kontrol("ofis: bağlam rozeti '≈120k' (m2)", _yazi_var("≈120k"))
	_kontrol("ofis: arka plan etiketi (m1)", _yazi_var(Yazi.arka_plan()))
	_kontrol("ofis: özet = giriş cümlesi (parantezli), madde parçası yok", _yazi_var("Üç incelemeci çalışıyor (üçü de Sonnet)") and not _yazi_var("Test uzmanı"))
	_kontrol("ofis: parçalı '·' metni yok", not _parcali_var())
	var so = load("res://scripts/sahne_ofis.gd")
	var a := {"state": "waiting", "bekleme_bas": 1000.0}
	var b := {"state": "waiting", "bekleme_bas": 500.0}
	var cw := {"state": "working"}
	Bekleme.sahte_sn = 2000.0
	_kontrol("sıralama: bekleyenler arasında en uzun bekleyen önce", so._sira_kucuk(b, a) and not so._sira_kucuk(a, b))
	_kontrol("sıralama: bekleyen çalışandan önce (mevcut mantık korunur)", so._sira_kucuk(a, cw) and not so._sira_kucuk(cw, a))
	Bekleme.sahte_sn = float(_guncel["now"])
	var liste: Array = app._ofis._etkin()
	var ilk_bek := ""
	for lm in liste:   # v10.2: rütbe önce (direktör, şeritler), bekleyen o sınıf içinde öne geçer
		if String(lm.get("state", "")) == "waiting":
			ilk_bek = String(lm["id"])
			break
	_kontrol("sıralama: etkin listede ilk bekleyen m2 (rütbe sırası içinde)", ilk_bek == "m2")

	print("== ofis: MarketSuite")
	app.geri()
	await _bekle(0.8)
	app.kat_ac(_kat_key_of("m3"))
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("ofis_marketsuite")
	_kontrol("ofis MarketSuite: '≈430k' (devir halkası)", _yazi_var("≈430k"))
	_kontrol("ofis MarketSuite: arka plan etiketi yok (m3 arka_plan değil)", not _yazi_var(Yazi.arka_plan()))

	print("== detay m1 / m2 / m3")
	app.geri()
	await _bekle(0.8)
	app.kat_ac(_kat_key_of("m1"))
	await _bekle(0.8)
	app.detay_ac("m1")
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("detay_m1")
	_kontrol("detay m1: 'Bağlam ≈312k / 1M · doluyor'", _yazi_var(Bekleme.baglam_metni({"token": 312000, "pencere": 1000000, "seviye": "uyari"})))
	_kontrol("detay m1: arka plan etiketi", _yazi_var(Yazi.arka_plan()))
	_kontrol("detay m1: durum hapı 'Çalışıyor' (bekleme metni yok)", _yazi_var(Dil.t("Çalışıyor")) and not _yazi_var(Dil.t("Seni bekliyor") + " ·"))
	_isci_satir_testleri("m1", true)
	await _kariyer_tikla()
	app.detay_ac("m2")
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("detay_m2")
	_kontrol("detay m2: hapta 'Seni bekliyor · 15 dk'", _yazi_var(Dil.t("Seni bekliyor · %s") % Bekleme.yas_metni(900.0)))
	_kontrol("detay m2: 'Bağlam ≈120k / 1M' (normal: 'doluyor' yok)", _yazi_var(Bekleme.baglam_metni({"token": 120000, "pencere": 1000000, "seviye": "normal"})) and not _yazi_var(Dil.t(" · doluyor")))
	_kontrol("detay m2: arka plan etiketi yok", not _yazi_var(Yazi.arka_plan()))
	app.geri()
	await _bekle(0.8)
	app.kat_ac(_kat_key_of("m3"))
	await _bekle(0.8)
	app.detay_ac("m3")
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("detay_m3")
	_kontrol("detay m3: 'yeni oturum öner' (devir)", _yazi_var(Dil.t(" · yeni oturum öner").trim_prefix(" · ")))
	_kontrol("detay m3: '≈430k'", _yazi_var("≈430k"))
	_isci_satir_testleri("m3", false)
	# baglam yoksa hata/çizim yok
	var m4 := {"id": "mx", "title": "Bağlamsız", "state": "idle", "last_active": 1795599000.0, "workers": []}
	app._detay.goster(m4, float(_guncel["now"]))
	await _ciz_bekle()
	_kontrol("detay: baglam boşsa 'Bağlam' yazısı yok, hata yok", not _yazi_var("≈"))
	await _yogunluk_kat_testi()

func _isci_satir_testleri(mid: String, uzun_bekle: bool) -> void:
	var ir: Dictionary = app._detay.isci_rect
	_kontrol("detay %s: işçi satırı rect'leri toplandı (%d)" % [mid, ir.size()], ir.size() > 0)
	var cakisma := false
	var iki_satir_ok := false
	var tum_kisalmamis := true
	for wid in ir:
		var e: Dictionary = ir[wid]
		var chip: Rect2 = e["chip"]
		for sr in e["satirlar"]:
			if (sr as Rect2).intersects(chip):
				cakisma = true
		if (e["satirlar"] as Array).size() == 2:
			iki_satir_ok = true
		if not (e["satir"] as Rect2).encloses(chip):
			tum_kisalmamis = false
	_kontrol("detay %s: durum hapı rect'i görev metni satırlarıyla kesişmiyor" % mid, not cakisma)
	_kontrol("detay %s: hap satır kutusunun içinde" % mid, tum_kisalmamis)
	if uzun_bekle:
		_kontrol("detay %s: uzun görev metni iki satıra sarıldı" % mid, iki_satir_ok)
		var w1: Dictionary = ir.get("w1", {})
		var s1 := ""
		var s2 := ""
		for k in Yazi.kayit:
			var t := String(k.get("m", ""))
			if t.begins_with("Blender'da Baron"):
				s1 = t
			elif s1 != "" and s2 == "" and t.find("…") >= 0 and int(k.get("px", 0)) == 12:
				s2 = t
		print("  1. satır: ", s1, " | 2. satır: ", s2)
		_kontrol("detay %s: 1. satır kesilmemiş (… yok), 2. satır '…' ile bitiyor" % mid, s1 != "" and not s1.ends_with("…") and s2.ends_with("…"))
		_kontrol("detay %s: w1 satır rect'inde 2 satır kaydı" % mid, (w1.get("satirlar", []) as Array).size() == 2)

func _kariyer_tikla() -> void:
	app._detay.kay.ofs = app._detay.kay.maks()
	await _ciz_bekle()
	await _kaydet("detay_isciler_%s" % String(app._detay.m.get("id", "")))
	var hedef := {}
	var gorunur := Rect2(app._detay._ic.position, app._detay._ic.size)
	for hd in app._detay._hedefler:
		if String(hd["tip"]) == "isci" and gorunur.encloses(hd["r"]):
			hedef = hd
	_kontrol("detay: kaydırılınca görünür işçi satırı hedefi var", not hedef.is_empty())
	if hedef.is_empty():
		return
	app.fare_tikla((hedef["r"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	await _bekle(0.8)
	_kontrol("detay: işçi satırı tıklaması Kariyer kartını açıyor (gorunum=%s)" % app.gorunum, app.gorunum == "kariyer")
	app.geri()
	await _bekle(0.8)
	_kontrol("kariyer: geri -> detay", app.gorunum == "detay")
	app._detay.kay.ofs = 0.0

func _gercek_testleri() -> void:
	print("== gerçek veri")
	var veri: Dictionary = app._veri
	var siraliyor := 0
	var sayac := 0
	for f in veri.get("floors", []):
		var mgrs: Array = f.get("managers", [])
		var etkin := mgrs.filter(func(m): return String(m.get("state", "")) != "away")
		if etkin.is_empty() or sayac >= 2:
			continue
		sayac += 1
		app.kat_ac(String(f["key"]))
		await _bekle(1.0)
		await _ciz_bekle()
		await _kaydet("ofis_%d" % sayac)
		_kontrol("gerçek ofis '%s': parçalı '·' metni yok" % String(f.get("name", "")), not _parcali_var())
		var baglamli := 0
		for s in app._ofis._satirlar:   # çizimde kullanılan müdür kayıtları (canlı veri değişse de tutarlı); kaydırılmamış listede görünenler
			if (s["r"] as Rect2).end.y < 396.0 or (s["r"] as Rect2).position.y > 660.0:
				continue
			var m: Dictionary = s["m"]
			if not (m.get("baglam", {}) as Dictionary).is_empty():
				baglamli += 1
				_kontrol("gerçek ofis: bağlam rozeti '%s' (%s)" % [Bekleme.token_metni(int(m["baglam"]["token"])), String(m.get("ad", ""))], _yazi_var(Bekleme.token_metni(int(m["baglam"]["token"]))))
			if String(m.get("state", "")) == "waiting":
				siraliyor += 1
				_kontrol("gerçek ofis: bekleyen için '%s' yazılı" % Bekleme.bekliyor_metni(m), _yazi_var(Bekleme.bekliyor_metni(m)))
			if bool(m.get("arka_plan", false)):
				_kontrol("gerçek ofis: arka plan etiketi (%s)" % String(m.get("ad", "")), _yazi_var(Yazi.arka_plan()))
		print("  kat %s: %d etkin müdür, %d bağlamlı görünen satır" % [String(f.get("name", "")), etkin.size(), baglamli])
		# detay: ilk işçisi olan müdür
		var hedef_m := etkin[0] as Dictionary
		for m in etkin:
			if (m.get("workers", []) as Array).size() > 0:
				hedef_m = m
				break
		app.detay_ac(String(hedef_m["id"]))
		await _bekle(0.8)
		await _ciz_bekle()
		await _kaydet("detay_%d" % sayac)
		hedef_m = app._detay.m   # çizilen kayıt
		_kontrol("gerçek detay: parçalı '·' metni yok", not _parcali_var())
		if not (hedef_m.get("baglam", {}) as Dictionary).is_empty():
			_kontrol("gerçek detay: '%s'" % Bekleme.baglam_metni(hedef_m["baglam"]), _yazi_var(Bekleme.baglam_metni(hedef_m["baglam"])))
		if String(hedef_m.get("state", "")) == "waiting":
			_kontrol("gerçek detay: '%s'" % Bekleme.bekliyor_metni(hedef_m), _yazi_var(Bekleme.bekliyor_metni(hedef_m)))
		if (hedef_m.get("workers", []) as Array).size() > 0:
			_isci_satir_testleri(String(hedef_m["id"]), false)
			await _kariyer_tikla()
		app.geri()
		await _bekle(0.8)
		app.geri()
		await _bekle(0.8)

## Yoğunluk etiketi kat bazlı: çalışansız katta bina "haldır" olsa da "haldır huldur" yazmaz.
func _yogunluk_kat_testi() -> void:
	print("== yoğunluk: kat bazlı")
	app.geri()
	await _bekle(0.8)
	app.yogunluk_zorla("haldir", false)
	await _bekle(0.8)
	app.kat_ac(_kat_key_of("m4"))
	await _bekle(0.8)
	await _ciz_bekle()
	await _kaydet("yogunluk_bos_kat")
	_kontrol("yoğunluk: çalışansız katta etkin seviye 'sakin'", app._ofis.seviye == "sakin" and app._ofis.bina_seviye == "haldir")
	_kontrol("yoğunluk: çalışansız katta 'haldır huldur' etiketi yok", not _yazi_var(Dil.t("haldır huldur")))
	app.geri()
	await _bekle(0.8)
	app.kat_ac(_kat_key_of("m1"))
	await _bekle(0.8)
	await _ciz_bekle()
	_kontrol("yoğunluk: çalışanlı katta (Fluff Frenzy) etkin seviye 'haldir'", app._ofis.seviye == "haldir")
	_kontrol("yoğunluk: çalışanlı katta 'haldır huldur' etiketi var", _yazi_var(Dil.t("haldır huldur")))
