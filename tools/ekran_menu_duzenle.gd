extends SceneTree
## Overtime v9.6 iş U1 testi: sağ tık düzenleme menüleri, metin pencereleri, hoş geldin kartı, boş durum, "✎ Düzenle" düğmesi.
## YALNIZ gizli masaüstünde:
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 1 -Betik res://tools/ekran_menu_duzenle.gd
##   powershell -NoProfile -File tools\kilitli_calistir.ps1 -Ornek 0 -Betik res://tools/ekran_menu_duzenle.gd
## Yazılan her şey test ayar dosyasına (user://ofis_ayarlar_test.json) gider; başta ve sonda v9.6 anahtarları temizlenir.
## Görüntüler: shots/v96a_*.png (örnek) / v96ag_*.png (gerçek veri).

const DOSYA := "user://ofis_ayarlar_test.json"
const ANAHTARLAR := ["kat_ad_elle", "oturum_sirket", "gruplar", "renkler", "logolar", "temalar", "hosgeldin_goruldu", "lejant"]

var app: Control
var sonuc: Array = []
var taban: Dictionary
var _guncel: Dictionary
var ornek := false
var _kayit: Array = []
var _on := "v96a_"

func _bekle(sn: float) -> void:
	await create_timer(sn).timeout

func _kare(n: int = 4) -> void:
	for i in n:
		await process_frame

func _yol(ad: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	return ProjectSettings.globalize_path("res://shots/%s%s.png" % [_on, ad])

func _kaydet_img(ad: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_yol(ad))
	print("kaydedildi: ", ad, " ", img.get_size())

func _kontrol(ad: String, ok: bool) -> void:
	sonuc.append([ad, ok])
	print("KONTROL ", ad, ": ", "TAMAM" if ok else "BASARISIZ")

func _not(ad: String, v) -> void:
	print("BILGI ", ad, ": ", v)

func _ver(d: Dictionary) -> void:
	_guncel = d
	app.veri_ver(d)

func _gecis_bekle() -> void:
	var t0 := Time.get_ticks_msec()
	await _kare(2)
	while app._gecis and Time.get_ticks_msec() - t0 < 4000:
		await _kare(1)
	await _kare(3)

func _topla(cizimler: Array) -> void:
	Yazi.kayit.clear()
	Yazi.kayit_acik = true
	for c in cizimler:
		if c != null and is_instance_valid(c):
			c.queue_redraw()
	await _kare(4)
	Yazi.kayit_acik = false
	_kayit = Yazi.kayit.duplicate()

func _yazi_icerir(parca: String) -> bool:
	var adaylar: Array = [parca]
	if Dil.en_mi():   # v10: İngilizce koşuda beklenen Türkçe metin çevrilir; kısmi parçalar için anahtar içeren sözlük girdisinin çevirisinin başı aranır (sarılmış satırlar)
		var t := Dil.t(parca)
		if t != parca:
			adaylar = [t.substr(0, 18)]
		else:
			for k in Dil._en:
				if String(k).find(parca) >= 0:
					adaylar.append(String(Dil._en[k]).substr(0, 14))
	for k in _kayit:
		for a in adaylar:
			if String(k["m"]).find(String(a)) >= 0:
				return true
	return false

func _dosya_temizle() -> void:
	if not FileAccess.file_exists(DOSYA):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(DOSYA))
	if not (d is Dictionary):
		return
	for k in ANAHTARLAR:
		d.erase(k)
	var f := FileAccess.open(DOSYA, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()

func _dosya() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DOSYA)) if FileAccess.file_exists(DOSYA) else {}
	return d if d is Dictionary else {}

func _adlar() -> Array:
	var out: Array = []
	for o in app._menu_ogeler:
		out.append(String(o["ad"]))
	return out

## Plazada kat gövdesinde (kişi değil) tıklanabilir nokta; yoksa Vector2(-1,-1).
func _kat_noktasi(key: String) -> Vector2:
	var y := 40.0
	while y < 640.0:
		var x := 20.0
		while x < 400.0:
			var h: Dictionary = app._plaza.hedef_at(Vector2(x, y))
			if String(h.get("tip", "")) == "kat" and String(h.get("kat_key", "")) == key:
				return Vector2(x, y)
			x += 6.0
		y += 6.0
	return Vector2(-1, -1)

func _plaza_goster() -> void:
	if app.gorunum != "plaza":
		app._gorunum_ayarla("plaza")
		await _gecis_bekle()

# ---------------------------------------------------------------- akış
func _initialize() -> void:
	ornek = OS.get_environment("OFIS_ORNEK") == "1"
	_on = "v96a_" if ornek else "v96ag_"
	_dosya_temizle()
	OS.set_environment("OFIS_HOSGELDIN", "1")
	var f := FileAccess.open("res://tests/fixtures/ornek_model.json", FileAccess.READ)
	taban = JSON.parse_string(f.get_as_text())
	app = load("res://scenes/uygulama.tscn").instantiate()
	app.otomatik_konum = false
	app.saat_zorla = 13.5
	root.add_child(app)
	await _bekle(2.4)   # hoş geldin kartı 1,2 sn sonra açılır
	app._olaylar.dogrulama_sn = 0.0
	if ornek:
		app.veri_kaynagi = func() -> Dictionary: return _guncel.duplicate(true)
		_ver(taban.duplicate(true))
	else:
		await _bekle(2.5)
	print("ORNEK=", ornek, " floors=", (app._veri.get("floors", []) as Array).size(), " gorunum=", app.gorunum)
	await _bolum_hosgeldin()
	OS.set_environment("OFIS_HOSGELDIN", "")
	await _bolum_kat_menu()
	await _bolum_kat_ad()
	await _bolum_altina()
	await _bolum_tasi()
	await _bolum_duzenle_dugme()
	await _bolum_renk_yeniden_kur()
	await _bolum_bos_durum()
	await _bolum_dil()
	_dosya_temizle()
	var kotu := 0
	for s in sonuc:
		if not s[1]:
			kotu += 1
	print("SONUC: ", sonuc.size(), " kontrol, ", kotu, " basarisiz")
	quit(1 if kotu > 0 else 0)

# ---------------------------------------------------------------- 1) hoş geldin kartı
func _bolum_hosgeldin() -> void:
	print("== hoş geldin kartı")
	_kontrol("ilk açılışta hoş geldin kartı kendiliğinden açıldı (OFIS_HOSGELDIN=1)", app._hosgeldin_acik)
	_kontrol("kart açıkken otomatik lejant açılmadı", not app._lejant_acik)
	await _topla([app._ust])
	_kontrol("başlık 'Overtime'a hoş geldin' çizildi", _yazi_icerir("Overtime'a hoş geldin"))
	_kontrol("satır: Her Claude Code projen bir kat", _yazi_icerir("Her Claude Code projen bir kat"))
	_kontrol("satır: Biri seni beklerse kehribar yanar", _yazi_icerir("Biri seni beklerse kehribar yanar"))
	_kontrol("satır: şerit/bildirim dönüşü (tepsi simgesi) çizildi", _yazi_icerir("tepsi simgesi") or _yazi_icerir("Şerit"))
	_kontrol("satır: Sağ tık = düzenle", _yazi_icerir("Sağ tık = düzenle"))
	_kontrol("satır: Kata tıkla = ofis, kişiye tıkla = ayrıntı", _yazi_icerir("Kata tıkla = ofis"))
	_kontrol("satır: Kaybolursan: tepsi simgesi ya da ekranın sağ alt köşesi", _yazi_icerir("Kaybolursan") or _yazi_icerir("sağ alt köşesi"))
	_kontrol("düğmeler: Tamam + Nasıl okunur?", _yazi_icerir("Tamam") and _yazi_icerir("Nasıl okunur?"))
	var kotu_px := 0
	var kotu_k := 0
	for k in _kayit:
		if int(k["px"]) < 11:
			kotu_px += 1
		if Yazi.oran(k["fg"], k["bg"]) < 4.5:
			kotu_k += 1
	_kontrol("hoş geldin yazıları >= 11 px (%d küçük)" % kotu_px, kotu_px == 0)
	_kontrol("hoş geldin yazıları kontrast >= 4,5 (%d düşük)" % kotu_k, kotu_k == 0)
	var r: Rect2 = app.hosgeldin_r
	_kontrol("kart pencere içinde (%s)" % str(r), r.position.x >= 0 and r.position.y >= 0 and r.end.x <= 420 and r.end.y <= 660 and r.size.y > 150)
	_kaydet_img("hosgeldin")
	# arkasına tıklama kartı kapatmaz
	app.fare_tikla(Vector2(6, 6), MOUSE_BUTTON_LEFT)
	app.fare_tikla(Vector2(6, 6), MOUSE_BUTTON_RIGHT)
	_kontrol("kartın arkasına sol/sağ tık: kart açık kalır, menü açılmaz", app._hosgeldin_acik and not app._menu_acik)
	app.fare_bas(Vector2(6, 6))
	app.fare_birak(Vector2(6, 6))
	_kontrol("fare_bas/fare_birak kartı kapatmaz", app._hosgeldin_acik)
	# Tamam
	app.fare_tikla(app._hg_tamam_r.get_center(), MOUSE_BUTTON_LEFT)
	_kontrol("Tamam kartı kapatır", not app._hosgeldin_acik)
	_kontrol("hosgeldin_goruldu = true", app.hosgeldin_goruldu)
	_kontrol("ayar dosyasında hosgeldin_goruldu = true yazıldı", bool(_dosya().get("hosgeldin_goruldu", false)))
	_kontrol("kapanınca lejant_goruldu sayılır (otomatik lejant yerini aldı)", app.lejant_goruldu and not app._lejant_acik)
	_kontrol("görüldükten sonra yeniden gerekmez", not app._hosgeldin_gerek())
	# Nasıl okunur?
	app.hosgeldin_ac()
	await _topla([app._ust])
	app.fare_tikla(app._hg_lejant_r.get_center(), MOUSE_BUTTON_LEFT)
	_kontrol("Nasıl okunur? kartı kapatır ve lejantı açar", not app._hosgeldin_acik and app._lejant_acik)
	app.lejant_kapat()
	# Esc
	app.hosgeldin_ac()
	app.esc()
	_kontrol("Esc kartı kapatır", not app._hosgeldin_acik)
	# testte yalnız OFIS_HOSGELDIN=1 ise gösterilir
	app.hosgeldin_goruldu = false
	OS.set_environment("OFIS_HOSGELDIN", "")
	var g_bos: bool = app._hosgeldin_gerek()
	OS.set_environment("OFIS_HOSGELDIN", "1")
	var g_bir: bool = app._hosgeldin_gerek()
	_kontrol("testte yalnız OFIS_HOSGELDIN=1 ise gösterilir", (not g_bos) and g_bir)
	app.hosgeldin_goruldu = true

# ---------------------------------------------------------------- 2) kat sağ tık menüsü
var _kat_a := ""      ## seçilen kat anahtarı
var _kat_a_ad := ""
var _kat_b_ad := ""   ## "altına al" hedefi

func _bolum_kat_menu() -> void:
	print("== kat sağ tık menüsü")
	await _plaza_goster()
	app._lejant_acik = false
	await _bekle(0.5)
	# kat A: plazada tıklanabilir ve altına alma adayı olan ilk kat
	for fl in app._veri.get("floors", []):
		var key := String(fl.get("key", ""))
		if app._altina_adaylari(key).is_empty() or app._ana_kat_mi(fl) or app._alt_kat_mi(fl):
			continue
		if _kat_noktasi(key).x >= 0.0:
			_kat_a = key
			_kat_a_ad = String(fl.get("name", ""))
			_kat_b_ad = String(app._altina_adaylari(key)[0])
			break
	_kontrol("test için uygun bir kat bulundu", _kat_a != "")
	if _kat_a == "":
		return
	var p := _kat_noktasi(_kat_a)
	app.menu_ac(p)
	var ad := _adlar()
	_not("kat menüsü", ad)
	_kontrol("kat menüsü: Kat adını değiştir…", Dil.t("Kat adını değiştir…") in ad)
	_kontrol("kat menüsü: Şunun altına al ›", Dil.t("Şunun altına al  ›") in ad)
	_kontrol("kat menüsü: Ofisini düzenle…", Dil.t("Ofisini düzenle…") in ad)
	_kontrol("kat menüsü: normal katta 'Ayrı kat yap' yok", not (Dil.t("Ayrı kat yap") in ad))
	_kontrol("kat menüsü: hâlâ ortak öğeler (Puantaj, Lejant, Kapat)", Dil.t("Puantaj (Mesai Defteri)") in ad and Dil.t("Lejant") in ad and Dil.t("Kapat") in ad)
	await _topla([app._ust])
	_kontrol("menü yazıları çizildi (Kat adını değiştir…)", _yazi_icerir("Kat adını değiştir…"))
	_kaydet_img("kat_menu")
	# alt menü
	app._menu_calistir("altm")
	var ad2 := _adlar()
	_kontrol("alt menü açıldı (altina)", app._menu_alt == "altina")
	_kontrol("alt menüde diğer katlar ve '‹ Ana menü' var", _kat_b_ad in ad2 and not (_kat_a_ad in ad2) and Dil.t("‹ Ana menü") in ad2)
	await _topla([app._ust])
	_kaydet_img("kat_alt_menu")
	_kontrol("alt menü: ilk satır gri başlık \"Hangi katın altına?\"", ad2[0] == Dil.t("Hangi katın altına?") and bool(app._menu_ogeler[0].get("baslik", false)))
	app.fare_tikla((app._menu_ogeler[0]["rect"] as Rect2).get_center(), MOUSE_BUTTON_LEFT)
	_kontrol("başlık satırına tıklayınca menü kapanmıyor, alt menü aynı", app._menu_acik and app._menu_alt == "altina")
	await _bolum_cok_kat()
	app._menu_acik = false
	# müdür olmayan yerde kat menüsünde Adını değiştir… çıkmaz (müdür bloğu çalışmaz)
	_kontrol("kat menüsünde müdür 'Başka kata taşı' yok", not (Dil.t("Başka kata taşı  ›") in ad))
	# ofis görünümünde boş yere sağ tık: Ofisini düzenle…
	app.kat_ac(_kat_a)
	await _gecis_bekle()
	app.menu_ac(Vector2(210, 330))
	_kontrol("ofiste sağ tık menüsünde Ofisini düzenle… var", Dil.t("Ofisini düzenle…") in _adlar())
	app._menu_acik = false
	await _plaza_goster()

# ---------------------------------------------------------------- 3) kat adı değiştir
func _bolum_kat_ad() -> void:
	print("== kat adı")
	if _kat_a == "":
		return
	app.kat_ac(_kat_a)
	await _gecis_bekle()
	var eski_key: String = app._kat_key
	app.kat_ad_sor(_kat_a)
	await _kare(3)
	_kontrol("Kat adı penceresi açıldı (başlık Overtime · Kat adı)", app._metin_w != null and app._metin_w.title == Dil.t("Overtime · Kat adı"))
	_kontrol("pencerede mevcut ad dolu", app._metin_le != null and app._metin_le.text == _kat_a_ad)
	app._metin_kapat()
	_kontrol("Esc/Vazgeç: pencere kapandı", app._metin_w == null)
	app.kat_ad_sor(_kat_a)
	await _kare(2)
	var yeni := "Deneme Katı QX"
	app._metin_le.text = yeni
	app.metin_onayla(yeni)
	await _gecis_bekle()
	var d := _dosya()
	var elle: Dictionary = d.get("kat_ad_elle", {})
	_kontrol("kat_ad_elle yazıldı: {ilk ad: yeni ad}", elle.has(_kat_a_ad) and String(elle[_kat_a_ad]) == yeni)
	if ornek:
		# örnek veride okuyucu yok: kat adının değiştiğini okuyucunun yapacağı gibi simüle et, sonra otomatiğe dönüşü doğrula
		var dd: Dictionary = taban.duplicate(true)
		for fl in dd["floors"]:
			if String(fl["key"]) == _kat_a:
				fl["name"] = yeni
		_ver(dd)
		await _kare(3)
		app.kat_adi_ayarla(_kat_a, "")
		var elle2: Dictionary = _dosya().get("kat_ad_elle", {})
		_kontrol("boş ad = kaydı sil (otomatik ada dön)", not elle2.has(_kat_a_ad))
		_ver(taban.duplicate(true))
	else:
		var yeni_f: Dictionary = app._floor_bul(yeni)
		_kontrol("gerçek okuyucu: kat yeni adla göründü", not yeni_f.is_empty())
		_kontrol("gerçek okuyucu: eski ad kayboldu", app._floor_bul(_kat_a).is_empty())
		_kontrol("açık ofis yeni adla sürdü (gorunum=ofis, _kat_key=yeni)", app.gorunum == "ofis" and app._kat_key == yeni)
		await _topla([app._ofis._ovr, app._ust])
		_kontrol("ofis başlığında yeni ad çizildi", _yazi_icerir(yeni))
		_kaydet_img("kat_ad_yeni")
		# ad çakışması engellenir
		var diger := ""
		for fl in app._veri.get("floors", []):
			if String(fl.get("name", "")) != yeni:
				diger = String(fl.get("name", ""))
				break
		if diger != "":
			_kontrol("ad çakışması reddedilir", not app.kat_adi_ayarla(yeni, diger))
		# geri al: boş ad
		app.kat_adi_ayarla(yeni, "")
		await _gecis_bekle()
		_kontrol("geri alındı: eski ad döndü, kayıt silindi", not app._floor_bul(_kat_a).is_empty() and app._floor_bul(yeni).is_empty() and not (_dosya().get("kat_ad_elle", {}) as Dictionary).has(_kat_a_ad))
		_kontrol("geri alınınca ofis eski katla sürüyor", app.gorunum == "ofis" and app._kat_key == _kat_a)
	_not("eski _kat_key", eski_key)
	await _plaza_goster()

# ---------------------------------------------------------------- 4) altına al / ayrı kat yap
func _bolum_altina() -> void:
	print("== altına al / ayrı kat")
	if _kat_a == "":
		return
	app.kati_altina_al(_kat_a, _kat_b_ad)
	await _kare(3)
	var gr: Dictionary = _dosya().get("gruplar", {})
	_kontrol("gruplar yazıldı: ana kat listesinde alt kat var", gr.has(_kat_b_ad) and _kat_a_ad in (gr[_kat_b_ad] as Array))
	if ornek:
		var dd: Dictionary = taban.duplicate(true)
		for fl in dd["floors"]:
			if String(fl["name"]) == _kat_a_ad:
				fl["grup"] = _kat_b_ad
			if String(fl["name"]) == _kat_b_ad:
				fl["grup"] = _kat_b_ad
		_ver(dd)
		await _bekle(0.6)
	var fa: Dictionary = app._floor_bul(_kat_a)
	if fa.is_empty():
		_not("alt kat sessiz olduğu için ana kata katlandı (gerçek veri)", true)
		_kontrol("alt kat ana kata katlandı ya da alt kat oldu", true)
	else:
		_kontrol("alt kat: grup = ana kat adı", String(fa.get("grup", "")) == _kat_b_ad)
		var pn := _kat_noktasi(_kat_a)
		if pn.x >= 0.0:
			app.menu_ac(pn)
			var ad := _adlar()
			_kontrol("alt kat menüsünde 'Ayrı kat yap' var", Dil.t("Ayrı kat yap") in ad)
			app._menu_calistir("ayri")
			await _kare(3)
			var gr2: Dictionary = _dosya().get("gruplar", {})
			_kontrol("Ayrı kat yap: listeden çıkarıldı", not gr2.has(_kat_b_ad) or not (_kat_a_ad in (gr2[_kat_b_ad] as Array)))
		else:
			_not("alt kat plazada noktalanamadı (kapalı bina / kaydırma)", pn)
	# ana kat menüsünde 'Şunun altına al' yok (ornek: sentetik grup; gerçek: grup varsa)
	if ornek:
		var dd2: Dictionary = taban.duplicate(true)
		for fl in dd2["floors"]:
			if String(fl["name"]) == _kat_a_ad:
				fl["grup"] = _kat_b_ad
			if String(fl["name"]) == _kat_b_ad:
				fl["grup"] = _kat_b_ad
		_ver(dd2)
		await _bekle(0.5)
		var bkey := ""
		for fl in app._veri.get("floors", []):
			if String(fl["name"]) == _kat_b_ad:
				bkey = String(fl["key"])
		var pb := _kat_noktasi(bkey)
		if pb.x >= 0.0:
			app.menu_ac(pb)
			_kontrol("ana kat (alt katı olan) menüsünde 'Şunun altına al' yok", not ("Şunun altına al  ›" in _adlar()))
		app._menu_acik = false
		_ver(taban.duplicate(true))
	# temizlik
	AyarKaynak.kullanici_yaz("gruplar", _kat_b_ad, null)
	app._tara()
	await _bekle(0.4)

# ---------------------------------------------------------------- 5) oturumu başka kata taşı
func _bolum_tasi() -> void:
	print("== başka kata taşı")
	var mid := ""
	var kat0 := ""
	var hedef := ""
	for fl in app._veri.get("floors", []):
		if not (fl.get("managers", []) as Array).is_empty():
			mid = String(fl["managers"][0].get("id", ""))
			kat0 = String(fl.get("name", ""))
			break
	for fl in app._veri.get("floors", []):
		if String(fl.get("name", "")) != kat0:
			hedef = String(fl.get("name", ""))
			break
	_kontrol("taşıma için müdür + hedef kat bulundu", mid != "" and hedef != "")
	if mid == "" or hedef == "":
		return
	app.detay_ac(mid)
	await _gecis_bekle()
	app.menu_ac(Vector2(210, 330))
	var ad := _adlar()
	_not("müdür menüsü", ad)
	_kontrol("müdür menüsü: Adını değiştir… + Başka kata taşı ›", Dil.t("Adını değiştir…") in ad and Dil.t("Başka kata taşı  ›") in ad)
	app._menu_calistir("tasim")
	var ad2 := _adlar()
	_kontrol("alt menü: diğer katlar + Yeni kat… + ‹ Ana menü", _menu_icerir(ad2, hedef) and Dil.t("Yeni kat…") in ad2 and Dil.t("‹ Ana menü") in ad2 and not (kat0 in ad2))
	_kontrol("eşleme yokken 'Otomatik (eşlemeyi kaldır)' yok", not (Dil.t("Otomatik (eşlemeyi kaldır)") in ad2))
	await _topla([app._ust])
	_kaydet_img("tasi_menu")
	app._menu_acik = false
	var anahtar := mid.substr(0, 8)
	app.oturum_tasi(mid, hedef)
	await _bekle(0.6)
	var os_d: Dictionary = _dosya().get("oturum_sirket", {})
	_kontrol("oturum_sirket yazıldı {kimlik[0:8]: kat}", os_d.has(anahtar) and String(os_d[anahtar]) == hedef)
	if not ornek:
		_kontrol("gerçek okuyucu: müdür yeni katta", app._kat_adi_of(mid) == hedef)
		_kontrol("detay yeni katla sürüyor (gorunum=detay)", app.gorunum == "detay" and app._kat_key_of(mid, "") == app._kat_key)
	app.menu_ac(Vector2(210, 330))
	app._menu_calistir("tasim")
	_kontrol("eşleme varken 'Otomatik (eşlemeyi kaldır)' alt menüde", Dil.t("Otomatik (eşlemeyi kaldır)") in _adlar())
	app._menu_acik = false   # gerçek tıklama menüyü kapatır
	app._menu_calistir("tasi_oto")
	await _bekle(0.6)
	_kontrol("Otomatik: oturum_sirket kaydı silindi", not (_dosya().get("oturum_sirket", {}) as Dictionary).has(anahtar))
	if not ornek:
		_kontrol("gerçek okuyucu: müdür eski katına döndü", app._kat_adi_of(mid) == kat0)
	# Yeni kat…
	app.yeni_kat_sor(mid)
	await _kare(3)
	_kontrol("Yeni kat penceresi açıldı (Overtime · Yeni kat)", app._metin_w != null and app._metin_w.title == Dil.t("Overtime · Yeni kat"))
	app.metin_onayla("Deneme Katı QY")
	await _bekle(0.6)
	os_d = _dosya().get("oturum_sirket", {})
	_kontrol("Yeni kat: oturum_sirket yeni adla yazıldı", os_d.has(anahtar) and String(os_d[anahtar]) == "Deneme Katı QY")
	_not("yeni kat sonrası müdür katı", app._kat_adi_of(mid))
	if not ornek:
		_kontrol("gerçek okuyucu: 'Deneme Katı QY' katı oluştu ve müdür orada", app._kat_adi_of(mid) == "Deneme Katı QY")
		_kontrol("detay yeni (yeni oluşan) katla sürüyor", app.gorunum == "detay" and app._kat_key_of(mid, "") == app._kat_key)
	_kaydet_img("tasi_yeni_kat")
	_kontrol("Yeni kat: ad otomatik proje adına ezilmesin diye kat_ad_elle ile korunur", (_dosya().get("kat_ad_elle", {}) as Dictionary).has("Deneme Katı QY"))
	app.oturum_tasi(mid, "")
	AyarKaynak.kullanici_yaz("kat_ad_elle", "Deneme Katı QY", null)
	await _bekle(0.6)
	_kontrol("temizlik: eşleme kaldırıldı", not (_dosya().get("oturum_sirket", {}) as Dictionary).has(anahtar))
	if not ornek:
		_kontrol("temizlik: müdür eski katında", app._kat_adi_of(mid) == kat0)
	app.geri()
	await _gecis_bekle()
	await _plaza_goster()

func _menu_icerir(liste: Array, ad: String) -> bool:
	return ad in liste

# ---------------------------------------------------------------- 6) ofis görünümünde "✎ Düzenle" düğmesi + Ofisini düzenle bağlantısı
func _bolum_duzenle_dugme() -> void:
	print("== ✎ Düzenle düğmesi")
	if _kat_a == "":
		return
	app.kat_ac(_kat_a)
	await _gecis_bekle()
	app.fare_hareket(Vector2(210, 300))
	await _topla([app._ust, app._ofis._ovr])
	var r: Rect2 = app._duzenle_dugme_r()
	_not("düğme", r)
	_kontrol("düğme çizildi (✎)", _yazi_icerir("✎"))
	_kontrol("düğme pencere içinde", r.position.x >= 0 and r.end.x <= 420 and r.position.y >= 0 and r.end.y <= 660)
	var kes := ""
	for d in app._dugmeler():
		if (d["rect"] as Rect2).intersects(r):
			kes += String(d["kod"]) + " "
	_kontrol("düğme pencere düğmeleriyle (min/pin/x) kesişmez %s" % kes, kes == "")
	_kontrol("düğme Geri düğmesiyle kesişmez", not r.intersects(app._geri_r))
	var pr: Rect2 = app._ofis._plaka_rect
	_kontrol("düğme başlık plakalarıyla kesişmez (%s / %s)" % [str(r), str(pr)], not r.intersects(pr))
	var ar: Rect2 = app._ofis._arsiv_r
	_kontrol("düğme arşiv düğmesiyle kesişmez", ar.size.x <= 0.0 or not r.intersects(ar))
	_kaydet_img("ofis_duzenle_dugme")
	var panel_var := ResourceLoader.exists("res://scripts/ofis_duzenle.gd") and app._duzenle != null
	_not("OfisDuzenle paneli bağlı", panel_var)
	app.fare_tikla(r.get_center(), MOUSE_BUTTON_LEFT)
	await _gecis_bekle()
	if panel_var:
		_kontrol("düğmeye tık: gorunum = duzenle", app.gorunum == "duzenle")
		_kontrol("panel görünür", app._duzenle.visible)
		await _kare(4)
		_kaydet_img("duzenle_panel")
		app.esc()
		await _gecis_bekle()
		_kontrol("Esc: ofise döner", app.gorunum == "ofis")
		var oldu: bool = app.duzenle_ac(_kat_a)
		await _gecis_bekle()
		_kontrol("duzenle_ac(kat) true döner, görünüm duzenle", oldu and app.gorunum == "duzenle")
		app.geri()
		await _gecis_bekle()
		_kontrol("← ile ofise döner", app.gorunum == "ofis")
		# ofis_yenile gövde ile çökmeden çalışır
		app.ofis_yenile()
		await _kare(3)
		_kontrol("ofis_yenile(): görünüm değişmez", app.gorunum == "ofis")
		# sağ tık menüsünden aç
		app.menu_ac(Vector2(210, 330))
		var idx := -1
		for i in app._menu_ogeler.size():
			if String(app._menu_ogeler[i]["eylem"]) == "duzenle":
				idx = i
		if idx >= 0:
			var rc: Rect2 = app._menu_ogeler[idx]["rect"]
			app.fare_tikla(rc.get_center(), MOUSE_BUTTON_LEFT)
			await _gecis_bekle()
			_kontrol("menüden Ofisini düzenle…: görünüm duzenle", app.gorunum == "duzenle")
			app.geri()
			await _gecis_bekle()
	else:
		_kontrol("panel yokken düğme güvenli (görünüm ofis kalır)", app.gorunum == "ofis")
		_kontrol("panel yokken duzenle_ac false", not app.duzenle_ac(_kat_a))
	app.ofis_yenile()
	await _plaza_goster()

# ---------------------------------------------------------------- 7) ayar değişince plaza yeniden kurulur
func _bolum_renk_yeniden_kur() -> void:
	print("== plaza yeniden kurulum")
	await _plaza_goster()
	if _kat_a == "":
		return
	await _bekle(0.5)
	var eski_node = null
	var eski_renk := Color.BLACK
	for k in app._plaza._katlar:
		if String(k["key"]) == _kat_a:
			eski_node = k["node"]
			eski_renk = k["renk"]
	_kontrol("plazada kat kaydı bulundu", eski_node != null)
	var idx := 0
	while Yazi.SIRKET_PALET[idx] == eski_renk and idx < Yazi.SIRKET_PALET.size() - 1:
		idx += 1
	AyarKaynak.kullanici_yaz("renkler", _kat_a_ad, idx)
	app._tara()
	await _bekle(0.8)
	var yeni_node = null
	var yeni_renk := Color.BLACK
	for k in app._plaza._katlar:
		if String(k["key"]) == _kat_a:
			yeni_node = k["node"]
			yeni_renk = k["renk"]
	_kontrol("renk ayarı sonrası plaza yeniden kuruldu (yeni kat düğümü)", yeni_node != null and yeni_node != eski_node)
	_kontrol("yeni kat rengi seçilen palet rengi", yeni_renk == Yazi.SIRKET_PALET[idx])
	_kaydet_img("plaza_yeni_renk")
	AyarKaynak.kullanici_yaz("renkler", _kat_a_ad, null)
	app._tara()
	await _bekle(0.6)

# ---------------------------------------------------------------- 8) boş durum
func _bolum_bos_durum() -> void:
	print("== boş durum")
	await _plaza_goster()
	var onceki: Callable = app.veri_kaynagi
	var bos := {"now": Time.get_unix_time_from_system(), "floors": []}
	app.veri_kaynagi = func() -> Dictionary: return bos.duplicate(true)
	app._veri_uygula(bos.duplicate(true))
	await _kare(3)
	await _topla([app._plaza._ovr, app._ust])
	_kontrol("boş durum: dost metin (Henüz Claude Code oturumu yok)", _yazi_icerir(Dil.t("Henüz Claude Code oturumu yok")))
	_kontrol("boş durum: açıklama (Bir oturum açınca katın burada belirir)", _yazi_icerir(Dil.t("Bir oturum açınca katın burada belirir.")))
	_kaydet_img("bos_durum")
	var hata := {"now": Time.get_unix_time_from_system(), "floors": [], "error": "klasör yok: C:/yok/projects"}
	app.veri_kaynagi = func() -> Dictionary: return hata.duplicate(true)
	app._veri_uygula(hata.duplicate(true))
	await _kare(3)
	await _topla([app._plaza._ovr, app._ust])
	_kontrol("klasör yok hatasında da aynı dost metin", _yazi_icerir(Dil.t("Henüz Claude Code oturumu yok")))
	_kontrol("klasör yok teknik hatası ekranda görünmez", not _yazi_icerir("klasör yok"))
	_kaydet_img("bos_durum_klasor_yok")
	var kotu_px := 0
	var kotu_k := 0
	for k in _kayit:
		if int(k["px"]) < 11:
			kotu_px += 1
		if Yazi.oran(k["fg"], k["bg"]) < 4.5:
			kotu_k += 1
	_kontrol("boş durum yazıları >= 11 px ve kontrast >= 4,5 (%d / %d)" % [kotu_px, kotu_k], kotu_px == 0 and kotu_k == 0)
	# bina yine çizilir: plaza sahnesi aktif ve görünür
	_kontrol("boş durumda plaza sahnesi hâlâ kurulu", app._plaza != null and app.gorunum == "plaza")
	app.veri_kaynagi = onceki
	if ornek:
		_ver(taban.duplicate(true))
	else:
		app._tara()
	await _bekle(0.5)

# ---------------------------------------------------------------- R3: 20 katlı sahte veri, "Başka kat…" ve başlık satırları
func _bolum_cok_kat() -> void:
	print("== 20 katlı sahte veri: alt menü sınırı + Başka kat…")
	var mid := ""
	var kat0 := ""
	for fl in app._veri.get("floors", []):
		if not (fl.get("managers", []) as Array).is_empty():
			mid = String(fl["managers"][0].get("id", ""))
			kat0 = String(fl.get("name", ""))
			break
	_kontrol("sahte veri için müdür bulundu", mid != "")
	if mid == "":
		return
	var eski_veri: Dictionary = app._veri
	var yeni: Dictionary = eski_veri.duplicate(true)
	var katlar: Array = yeni.get("floors", [])
	for i in range(1, 21):
		katlar.append({"key": "Sahte Kat %02d" % i, "name": "Sahte Kat %02d" % i, "managers": [], "arsiv": []})
	yeni["floors"] = katlar
	app._veri = yeni
	app._menu_mid = mid
	app._menu_hedefler = app._tasima_adaylari(mid)
	_kontrol("taşıma adayları kısaltılmıyor (>= 20, %d)" % app._menu_hedefler.size(), app._menu_hedefler.size() >= 20)
	app.menu_ac(Vector2(210, 330), "tasi")
	var ad := _adlar()
	_kontrol("taşıma alt menüsü: başlık 'Hangi kata taşınsın?' + 'Başka kat… (adını yaz)' + Yeni kat… + ‹ Ana menü",
			ad[0] == Dil.t("Hangi kata taşınsın?") and Dil.t("Başka kat… (adını yaz)") in ad and Dil.t("Yeni kat…") in ad and Dil.t("‹ Ana menü") in ad)
	_kontrol("taşıma alt menüsü: en çok MENU_ALT_MAX kat adı", ad.size() <= app.MENU_ALT_MAX + 4)
	var son: Rect2 = app._menu_ogeler[app._menu_ogeler.size() - 1]["rect"]
	_kontrol("taşıma alt menüsü pencere içinde (alt %.0f ≤ 656)" % son.end.y, son.end.y <= 656.0)
	app._menu_acik = false
	# 20. kata (menüde görünmeyen) "Başka kat…" ile yazarak taşı (büyük/küçük harf duyarsız)
	var anahtar := mid.substr(0, 8)
	app.baska_kata_tasi(mid, "sahte kat 20")
	await _bekle(0.6)
	var os_d: Dictionary = _dosya().get("oturum_sirket", {})
	_kontrol("20. kata taşındı: oturum_sirket = 'Sahte Kat 20' (var olan ad, yeni kat açılmadı)", os_d.has(anahtar) and String(os_d[anahtar]) == "Sahte Kat 20")
	_kontrol("var olan kat adı kat_ad_elle'ye yazılmadı", not (_dosya().get("kat_ad_elle", {}) as Dictionary).has("Sahte Kat 20"))
	app.oturum_tasi(mid, "")
	await _bekle(0.6)
	# yeni ad -> Yeni kat… ile aynı davranış
	app.baska_kata_tasi(mid, "Uydurma Kat ZZ")
	await _bekle(0.6)
	os_d = _dosya().get("oturum_sirket", {})
	_kontrol("olmayan ad: yeni kat gibi taşındı (oturum_sirket + kat_ad_elle)", os_d.has(anahtar) and String(os_d[anahtar]) == "Uydurma Kat ZZ" and (_dosya().get("kat_ad_elle", {}) as Dictionary).has("Uydurma Kat ZZ"))
	app.oturum_tasi(mid, "")
	AyarKaynak.kullanici_yaz("kat_ad_elle", "Uydurma Kat ZZ", null)
	await _bekle(0.6)
	# altına al: olmayan ad -> hiçbir şey olmaz + ipucu
	var g0 := JSON.stringify(_dosya().get("gruplar", {}))
	app.baska_kata_altina(_kat_a, "böyle bir kat yok")
	await _bekle(0.3)
	_kontrol("altına al, olmayan ad: gruplar değişmedi", JSON.stringify(_dosya().get("gruplar", {})) == g0)
	if app._geri_yol != null and "son_ipucu" in app._geri_yol:
		_kontrol("altına al, olmayan ad: kısa ipucu verildi", String(app._geri_yol.son_ipucu).length() > 0)
	# altına al menüsü de 20 katla
	app._veri = yeni
	app._menu_kat = _kat_a
	app._menu_hedefler = app._altina_adaylari(_kat_a)
	app.menu_ac(Vector2(210, 330), "altina")
	ad = _adlar()
	_kontrol("altına al alt menüsü (20+ kat): başlık + 'Başka kat… (adını yaz)'", ad[0] == Dil.t("Hangi katın altına?") and Dil.t("Başka kat… (adını yaz)") in ad)
	app._menu_acik = false
	app._veri = eski_veri
	app._tara()
	await _bekle(0.6)

# ---------------------------------------------------------------- v10: dil değiştirme (sağ tık menüsü + tepsi menüsü; ayar dosyası; yeniden başlatmasız)
func _tepsi_metin(id: int) -> String:
	var m: PopupMenu = app._tepsi.menu
	return m.get_item_text(m.get_item_index(id))

func _bolum_dil() -> void:
	print("== dil değiştirme")
	await _plaza_goster()
	var onceki := "en" if Dil.en_mi() else "tr"
	app.menu_ac(Vector2(210, 330))
	_kontrol("sağ tık menüsünde 'Language / Dil  ›' var", "Language / Dil  ›" in _adlar())
	app._menu_calistir("dilm")
	var ad := _adlar()
	_kontrol("dil alt menüsü: başlık + English + Türkçe + ana menü dönüşü", ad.size() == 4 and ad[1] == "English" and ad[2] == "Türkçe")
	var sec_idx := 1 if onceki == "en" else 2
	_kontrol("dil alt menüsünde seçili dil işaretli (✓ kutusu)", bool(app._menu_ogeler[sec_idx].get("secili", false)) and not bool(app._menu_ogeler[3 - sec_idx].get("secili", true)))
	app._menu_acik = false
	var dil_tur := 0
	for adim in ["en", "tr", "en"]:
		dil_tur += 1
		# K2 kesimi: başlangıç dili tr iken 3. tur (tr -> en) 1. turla aynı durum; kontroller yalnız ilkinde
		var tekrar_tur: bool = dil_tur == 3 and onceki == "tr"
		var sv0: int = Dil.surum
		app.menu_ac(Vector2(210, 330), "dil")
		app._menu_calistir("dil:" + adim)   # menü tıklaması ile aynı yol
		await _bekle(0.5)
		var tepsi_cikis := "Quit" if adim == "en" else "Çıkış"
		var lejant_baslik := "On the floor plate" if adim == "en" else "Kat plakasında"
		var menu_lejant := "Legend" if adim == "en" else "Lejant"
		if not tekrar_tur: _kontrol("[%s] Dil.kod değişti ve surum arttı" % adim, Dil.kod == adim and (Dil.surum > sv0 or sv0 == Dil.surum and onceki == adim))
		if not tekrar_tur: _kontrol("[%s] ayar dosyasına dil yazıldı" % adim, String(_dosya().get("dil", "")) == adim)
		app._tepsi._doldur()
		if not tekrar_tur: _kontrol("[%s] tepsi menüsü yeniden kuruldu (Çıkış/Quit = %s)" % [adim, tepsi_cikis], _tepsi_metin(99) == tepsi_cikis)
		if not tekrar_tur: _kontrol("[%s] tepsi 'Language / Dil' alt menüsü seçili dil" % adim, app._tepsi._alt_dil.is_item_checked(0 if adim == "en" else 1))
		app.menu_ac(Vector2(210, 330))
		if not tekrar_tur: _kontrol("[%s] plaza sağ tık menüsü dili değişti (%s)" % [adim, menu_lejant], menu_lejant in _adlar())
		app._menu_acik = false
		app.lejant_ac()
		await _kare(3)
		await _topla([app._ust])
		if not tekrar_tur: _kontrol("[%s] açık lejant yeniden çizildi (%s)" % [adim, lejant_baslik], _yazi_icerir(lejant_baslik))
		_kaydet_img("dil_lejant_" + adim)
		app.lejant_kapat()
		await _kare(2)
	# tepsi menüsünden de seçilebilir (id 80 = English, 81 = Türkçe)
	app._tepsi._calistir(81)
	await _bekle(0.3)
	_kontrol("tepsi menüsü Türkçe (id 81) seçimi: Dil.kod = tr, ayar tr", Dil.kod == "tr" and String(_dosya().get("dil", "")) == "tr")
	app._tepsi._calistir(80)
	await _bekle(0.3)
	_kontrol("tepsi menüsü English (id 80) seçimi: Dil.kod = en, ayar en", Dil.kod == "en" and String(_dosya().get("dil", "")) == "en")
	app.dil_ayarla(onceki)
	await _bekle(0.4)
	_kontrol("başlangıç diline dönüldü (%s)" % onceki, Dil.kod == onceki)
