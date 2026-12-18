extends "res://scripts/uyg_diyalog.gd"
## Uygulama katmanı 5/6: sağ tık menüsü + kat/oturum düzenleme menüleri.

# ---------------------------------------------------------------- v9.6: kat / oturum düzenleme menüleri + metin penceresi
static func _alt_kat_mi(f: Dictionary) -> bool:
	var g := String(f.get("grup", ""))
	return g != "" and g != String(f.get("name", ""))

static func _ana_kat_mi(f: Dictionary) -> bool:
	var g := String(f.get("grup", ""))
	return g != "" and g == String(f.get("name", ""))

## Kat sağ tık menüsü öğeleri.
func _kat_menu_ogeleri(key: String) -> void:
	var f := _floor_bul(key)
	if f.is_empty():
		return
	_menu_ogeler.append({"ad": Dil.t("Kat adını değiştir…"), "eylem": "katad"})
	if not _altina_adaylari(key).is_empty():
		_menu_ogeler.append({"ad": Dil.t("Şunun altına al  ›"), "eylem": "altm"})
	if _alt_kat_mi(f):
		_menu_ogeler.append({"ad": Dil.t("Ayrı kat yap"), "eylem": "ayri"})
	_menu_ogeler.append({"ad": Dil.t("Ofisini düzenle…"), "eylem": "duzenle"})

const MENU_ALT_MAX := 14   ## alt menüde en çok bu kadar kat adı (pencere 660 px)

## "Şunun altına al" adayları: kendisi ve bir ana kat olan kat başka katın altına alınmaz; alt katlar aday değil.
func _altina_adaylari(key: String) -> Array:
	var f := _floor_bul(key)
	var out: Array = []
	if f.is_empty() or _ana_kat_mi(f):
		return out
	for g in _veri.get("floors", []):
		if String(g.get("key", "")) == key or _alt_kat_mi(g) or String(g.get("name", "")) == String(f.get("grup", "")):
			continue
		out.append(String(g.get("name", "")))
	return out

## "Başka kata taşı" adayları: oturumun şimdiki katı hariç diğer kat adları.
func _tasima_adaylari(mid: String) -> Array:
	var simdiki := _kat_adi_of(mid)
	var out: Array = []
	for g in _veri.get("floors", []):
		var ad := String(g.get("name", ""))
		if ad != simdiki:
			out.append(ad)
	return out

## v9.6.2: "Başka kat… (adını yaz)" ve test kancaları. Ad büyük/küçük harf duyarsız var olan bir kata eşlenir.
func _kat_adi_bul(ad: String) -> String:
	ad = ad.strip_edges().to_lower()
	if ad == "":
		return ""
	for g in _veri.get("floors", []):
		if String(g.get("name", "")).to_lower() == ad:
			return String(g.get("name", ""))
	return ""

func baska_kata_tasi(mid: String, yazilan: String) -> void:
	yazilan = yazilan.strip_edges()
	if yazilan == "":
		return
	var var_ad := _kat_adi_bul(yazilan)
	if var_ad != "":
		oturum_tasi(mid, var_ad)
	else:
		yeni_kata_tasi(mid, yazilan)   # yoksa "Yeni kat…" ile aynı

func baska_kata_altina(kat_key: String, yazilan: String) -> void:
	var var_ad := _kat_adi_bul(yazilan)
	if var_ad == "" or not var_ad in _altina_adaylari(kat_key):
		_ipucu(Dil.t("Overtime — Kat"), Dil.t("\"%s\" adında uygun bir kat yok.") % yazilan.strip_edges())
		return
	kati_altina_al(kat_key, var_ad)

## Kat adı penceresi (panel "Değiştir…" düğmesi de bunu çağırır). YALNIZ kullanıcı tıklamasıyla.
func kat_ad_sor(kat_key: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return
	var ad := String(f.get("name", ""))
	_metin_ac(Dil.t("Overtime · Kat adı"), Dil.t("Kat adı · %s") % ad, ad, Dil.t("Enter: kaydet · Esc: vazgeç · boş bırak: otomatik ad"),
			func(t: String): kat_adi_ayarla(kat_key, t))

## Katın adını kullanıcı katmanına yazar: kat_ad_elle {ilk ad: yeni ad}. Boş / ilk adla aynı = kaydı sil (otomatiğe dön). Hemen taranır.
## Dönüş: false = ad çakışması / kat yok / değişiklik yok.
func kat_adi_ayarla(kat_key: String, yeni: String) -> bool:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return false
	var ad := String(f.get("name", ""))
	yeni = yeni.strip_edges()
	var elle := AyarKaynak.sozluk("kat_ad_elle")
	var ilk := ad
	for k in elle:
		if String(elle[k]) == ad:
			ilk = String(k)
			break
	var hedef_ad := ilk if (yeni == "" or yeni == ilk) else yeni
	if hedef_ad == ad:
		return false
	for g in _veri.get("floors", []):
		if String(g.get("key", "")) != kat_key and String(g.get("name", "")) == hedef_ad:
			_ipucu(Dil.t("Overtime — Kat adı"), Dil.t("\"%s\" adında bir kat zaten var.") % hedef_ad)
			return false
	if hedef_ad == ilk:
		AyarKaynak.kullanici_yaz("kat_ad_elle", ilk, null)
	else:
		AyarKaynak.kullanici_yaz("kat_ad_elle", ilk, hedef_ad)
	# okuyucuda anahtar = ad: açık ofis/detay yeni adla sürsün (taramadan ÖNCE; yoksa veri_ver kat yok sanıp plazaya atar)
	if _kat_key == kat_key and String(f.get("key", "")) == ad:
		_kat_key = hedef_ad
	_tara()
	return true

## Katı başka katın altına al: gruplar {ana: [alt…]} TAM liste yazılır; önce başka gruplardan çıkarılır.
func kati_altina_al(kat_key: String, ana_ad: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty() or ana_ad == "":
		return
	var ad := String(f.get("name", ""))
	var g := AyarKaynak.sozluk("gruplar")
	for k in g:
		if String(k) != ana_ad and g[k] is Array and ad in (g[k] as Array):
			AyarKaynak.kullanici_yaz("gruplar", String(k), (g[k] as Array).filter(func(x): return String(x) != ad))
	var l: Array = (g[ana_ad] as Array).duplicate() if g.get(ana_ad) is Array else []
	if not ad in l:
		l.append(ad)
	AyarKaynak.kullanici_yaz("gruplar", ana_ad, l)
	_tara()

## Alt katı ayrı kat yap: bulunduğu grup listesinden çıkar (TAM liste yeniden yazılır).
func kati_ayri_yap(kat_key: String) -> void:
	var f := _floor_bul(kat_key)
	if f.is_empty():
		return
	var ad := String(f.get("name", ""))
	var g := AyarKaynak.sozluk("gruplar")
	var bulundu := false
	for k in g:
		if g[k] is Array and ad in (g[k] as Array):
			AyarKaynak.kullanici_yaz("gruplar", String(k), (g[k] as Array).filter(func(x): return String(x) != ad))
			bulundu = true
	if not bulundu and String(f.get("grup", "")) != "":
		AyarKaynak.kullanici_yaz("gruplar", String(f["grup"]), [])
	_tara()

## Oturumu bir kata taşı: oturum_sirket {oturum kimliğinin ilk 8 karakteri: kat adı}. kat boş = otomatiğe dön (eşlemeyi kaldır).
func oturum_tasi(mid: String, kat: String) -> void:
	var anahtar := _esleme_anahtari(mid)
	if anahtar == "":
		return
	kat = kat.strip_edges()
	AyarKaynak.kullanici_yaz("oturum_sirket", anahtar, null if kat == "" else kat)
	_tara()   # detaydaki oturum yeni katla sürer (veri_ver)

## "Yeni kat…": oturumu henüz olmayan bir kat adına taşır.
func yeni_kat_sor(mid: String) -> void:
	_metin_ac(Dil.t("Overtime · Yeni kat"), Dil.t("Yeni kat adı"), "", Dil.t("Enter: taşı · Esc: vazgeç"),
			func(t: String): yeni_kata_tasi(mid, t))

## Yeni (henüz olmayan) kat adı: okuyucunun otomatik proje adı bu adı ezmesin diye kat_ad_elle {ad: ad} ile korunur (v9.2 otomatik ad, v9.6 elle ad kuralı).
func yeni_kata_tasi(mid: String, ad: String) -> void:
	ad = ad.strip_edges()
	if ad == "":
		return
	var var_mi := false
	for g in _veri.get("floors", []):
		if String(g.get("name", "")) == ad:
			var_mi = true
	if not var_mi and not AyarKaynak.sozluk("kat_ad_elle").has(ad):
		AyarKaynak.kullanici_yaz("kat_ad_elle", ad, ad)
	oturum_tasi(mid, ad)

# ---------------------------------------------------------------- menü
## Sağ tık hedefi: {mid, wid} ya da {} (kişi, oturum kartı; detayda açık oturum).
func _baglam(p: Vector2) -> Dictionary:
	if _plaza == null:
		return {}
	if gorunum == "detay":
		var dh: Dictionary = _detay.hedef_at(p)
		return {"mid": _mid, "wid": String(dh.get("wid", "")) if String(dh.get("tip", "")) == "isci" else ""}
	if gorunum == "puantaj" or gorunum == "kariyer" or gorunum == "duzenle" or gorunum == "ekip" or gorunum == "brifing":
		return {}
	var h: Dictionary = _sahne().hedef_at(p)
	var tip := String(h.get("tip", ""))
	if tip == "kisi" or tip == "kart":
		return {"mid": String(h.get("mid", "")), "wid": String(h.get("wid", ""))}
	if tip == "kat" and gorunum == "plaza":   # v9.6: plazada kat üstüne sağ tık
		return {"kat": String(h.get("kat_key", ""))}
	return {}

func menu_ac(p: Vector2, alt := "") -> void:
	_menu_ogeler.clear()
	_menu_alt = alt
	_menu_nokta = p
	var b := _baglam(p) if alt == "" else {}
	if alt == "":
		_menu_mid = String(b.get("mid", ""))
		_menu_kat = String(b.get("kat", ""))
		if _menu_kat == "" and _menu_mid != "":
			_menu_kat = _kat_key_of(_menu_mid, "")
		if _menu_kat == "" and gorunum in ["ofis", "detay"]:
			_menu_kat = _kat_key
	if alt == "altina":
		_menu_ogeler.append({"ad": Dil.t("Hangi katın altına?"), "baslik": true, "eylem": ""})
		var an := _menu_hedefler.size() if _menu_hedefler.size() <= MENU_ALT_MAX else MENU_ALT_MAX - 1
		for i in an:
			_menu_ogeler.append({"ad": String(_menu_hedefler[i]), "eylem": "altina:%d" % i})
		if _menu_hedefler.size() > MENU_ALT_MAX:
			_menu_ogeler.append({"ad": Dil.t("Başka kat… (adını yaz)"), "eylem": "altina_baska"})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "tasi":
		_menu_ogeler.append({"ad": Dil.t("Hangi kata taşınsın?"), "baslik": true, "eylem": ""})
		var tn := _menu_hedefler.size() if _menu_hedefler.size() <= MENU_ALT_MAX else MENU_ALT_MAX - 1
		for i in tn:
			_menu_ogeler.append({"ad": String(_menu_hedefler[i]), "eylem": "tasi:%d" % i})
		if _menu_hedefler.size() > MENU_ALT_MAX:
			_menu_ogeler.append({"ad": Dil.t("Başka kat… (adını yaz)"), "eylem": "tasi_baska"})
		_menu_ogeler.append({"ad": Dil.t("Yeni kat…"), "eylem": "tasi_yeni"})
		if AyarKaynak.sozluk("oturum_sirket").has(_esleme_anahtari(_menu_mid)):
			_menu_ogeler.append({"ad": Dil.t("Otomatik (eşlemeyi kaldır)"), "eylem": "tasi_oto"})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "" and b.has("kat"):
		_kat_menu_ogeleri(_menu_kat)
	if alt == "" and b.is_empty() and gorunum == "ofis" and _menu_kat != "":
		_menu_ogeler.append({"ad": Dil.t("Ofisini düzenle…"), "eylem": "duzenle"})
	if alt == "" and (b.has("kat") or (b.has("mid") and not _mudur_bul(String(b["mid"])).is_empty())) and _menu_kat != "":
		_menu_ogeler.append({"ad": Dil.t("Ekip ağacı"), "eylem": "ekip:%s" % _menu_kat})   # v10.2b
	if alt == "dil":
		var dk := "en" if Dil.en_mi() else "tr"
		_menu_ogeler.append({"ad": "Language / Dil", "baslik": true, "eylem": ""})   # dil: yok
		_menu_ogeler.append({"ad": "English", "eylem": "dil:en", "secili": dk == "en"})
		_menu_ogeler.append({"ad": "Türkçe", "eylem": "dil:tr", "secili": dk == "tr"})   # dil: yok
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "gorunum":
		for i in PLAZA_GORUNUMLER.size():
			_menu_ogeler.append({"ad": Dil.t(PLAZA_GORUNUM_AD[i]), "eylem": "pg:%s" % PLAZA_GORUNUMLER[i], "secili": plaza_gorunum == PLAZA_GORUNUMLER[i]})
		_menu_ogeler.append({"ad": Dil.t("‹ Ana menü"), "eylem": "anamenu"})
	if alt == "" and b.has("mid") and not _mudur_bul(String(b["mid"])).is_empty():
		var bm := _mudur_bul(String(b["mid"]))
		_menu_ogeler.append({"ad": Dil.t("Adını değiştir…"), "eylem": "isim:" + JSON.stringify([String(b["mid"]), String(b["wid"])])})
		if String(b["wid"]) == "" and String(bm.get("local_id", "")) != "":   # v10.2: rol (şerit etiketi) elle
			_menu_ogeler.append({"ad": Dil.t("Rolü değiştir…"), "eylem": "rol:%s" % b["mid"]})
		if String(b["wid"]) == "":   # v9.6: oturumu başka kata taşı
			_menu_ogeler.append({"ad": Dil.t("Başka kata taşı  ›"), "eylem": "tasim"})
		var kad := String(bm.get("kisi_ad", bm.get("ad", "")))
		var ktur := "mudur"
		if String(b["wid"]) != "":
			ktur = "isci"
			for kw in bm.get("workers", []):
				if String(kw.get("id", "")) == String(b["wid"]):
					kad = String(kw.get("ad", ""))
		if kad != "":
			_menu_ogeler.append({"ad": Dil.t("Kariyer"), "eylem": "kariyer:%s:%s" % [ktur, kad]})
		if String(b["wid"]) == "" and (cevap_verilebilir(String(b["mid"])) or oturum_acilabilir(String(b["mid"]))):
			if cevap_verilebilir(String(b["mid"])):
				var ad := Dil.t("Claude'a cevap yaz…") if String(bm.get("provider", "claude")) == "claude" else Dil.t("%s oturumuna cevap yaz…") % OturumAdaptor.gorunen_ad(String(bm.get("provider", "claude")))
				_menu_ogeler.append({"ad": ad, "eylem": "cevap:%s" % b["mid"]})
			_menu_ogeler.append({"ad": Dil.t("Oturumu aç"), "eylem": "ac:%s" % b["mid"]})
		if String(b["wid"]) == "" and String(bm.get("state", "")) == "waiting":
			_menu_ogeler.append({"ad": Dil.t("Boşver (cevap gerekmiyor)"), "eylem": "bosver:%s" % b["mid"]})
	if alt == "":
		if gorunum != "plaza":
			_menu_ogeler.append({"ad": Dil.t("Geri"), "eylem": "geri"})
		if gorunum != "puantaj":
			_menu_ogeler.append({"ad": Dil.t("Puantaj (Mesai Defteri)"), "eylem": "puantaj"})
		_menu_ogeler.append({"ad": Dil.t("Plaza görünümü  ›"), "eylem": "pgm"})
		_menu_ogeler.append({"ad": Dil.t("Hep üstte"), "eylem": "ust", "kutu": true})
		if _mac_mi():
			_menu_ogeler.append({"ad": Dil.t("Masaüstü widgetı"), "eylem": "masaustu_widget", "kutu": true, "secili": masaustu_widget})
		for o in [[1.0, Dil.t("Boyut 1×")], [1.5, Dil.t("Boyut 1,5×")], [2.0, Dil.t("Boyut 2×")]]:
			_menu_ogeler.append({"ad": o[1], "eylem": "olcek:%s" % str(o[0]), "secili": absf(olcek - o[0]) < 0.01})
		_menu_ogeler.append({"ad": Dil.t("Şerit modu"), "eylem": "mod:serit"})
		_menu_ogeler.append({"ad": Dil.t("Yalnız bildirim"), "eylem": "mod:bildirim"})
		_menu_ogeler.append({"ad": "Language / Dil  ›", "eylem": "dilm"})   # dil: yok (iki dilli etiket)
		_menu_ogeler.append({"ad": Dil.t("Lejant"), "eylem": "lejant"})
		_menu_ogeler.append({"ad": Dil.t("Kapat"), "eylem": "kapat"})
	var mw := MENU_W
	var mh := _menu_ogeler.size() * MENU_SATIR + 12.0
	_menu_pos = Vector2(clampf(p.x, 4.0, W - mw - 4.0), clampf(p.y, 4.0, H - mh - 4.0))
	for i in _menu_ogeler.size():
		_menu_ogeler[i]["rect"] = Rect2(_menu_pos + Vector2(6, 6 + i * MENU_SATIR), Vector2(mw - 12, MENU_SATIR))
	_menu_acik = true
	_menu_hover = -1
	_ust.queue_redraw()
	_poli_iste()

var _menu_isliyor := false

func _menu_calistir(e: String) -> void:
	if e.is_empty() or _menu_isliyor:
		return
	_menu_isliyor = true
	_menu_calistir_impl(e)
	_menu_isliyor = false


func _menu_calistir_impl(e: String) -> void:
	if e == "pgm":
		menu_ac(_menu_nokta, "gorunum")
	elif e == "dilm":
		menu_ac(_menu_nokta, "dil")
	elif e.begins_with("dil:"):
		dil_ayarla(e.substr(4))
	elif e == "anamenu":
		menu_ac(_menu_nokta)
	elif e == "katad":
		kat_ad_sor(_menu_kat)
	elif e == "altm":
		_menu_hedefler = _altina_adaylari(_menu_kat)
		menu_ac(_menu_nokta, "altina")
	elif e.begins_with("altina:"):
		var ai := int(e.substr(7))
		if ai >= 0 and ai < _menu_hedefler.size():
			kati_altina_al(_menu_kat, String(_menu_hedefler[ai]))
	elif e == "ayri":
		kati_ayri_yap(_menu_kat)
	elif e == "duzenle":
		duzenle_ac(_menu_kat)
	elif e == "tasim":
		_menu_hedefler = _tasima_adaylari(_menu_mid)
		menu_ac(_menu_nokta, "tasi")
	elif e.begins_with("tasi:"):
		var ti := int(e.substr(5))
		if ti >= 0 and ti < _menu_hedefler.size():
			oturum_tasi(_menu_mid, String(_menu_hedefler[ti]))
	elif e == "tasi_yeni":
		yeni_kat_sor(_menu_mid)
	elif e == "tasi_baska":
		var mid_t := _menu_mid
		_metin_ac(Dil.t("Overtime · Başka kat"), Dil.t("Kat adı (var olan ya da yeni)"), "", Dil.t("Enter: taşı · Esc: vazgeç"),
				func(t: String): baska_kata_tasi(mid_t, t))
	elif e == "altina_baska":
		var kat_t := _menu_kat
		_metin_ac(Dil.t("Overtime · Başka kat"), Dil.t("Hangi katın altına? Kat adı"), "", Dil.t("Enter: altına al · Esc: vazgeç"),
				func(t: String): baska_kata_altina(kat_t, t))
	elif e == "tasi_oto":
		oturum_tasi(_menu_mid, "")
	elif e.begins_with("pg:"):
		plaza_gorunum_ayarla(e.substr(3))
	elif e == "geri":
		geri()
	elif e == "ust":
		_ustte_degistir()
	elif e == "masaustu_widget":
		call("masaustu_widget_ayarla", not masaustu_widget)
	elif e.begins_with("olcek:"):
		olcek_ayarla(float(e.substr(6)))
	elif e.begins_with("mod:"):
		mod_uygula(e.substr(4))
	elif e.begins_with("isim:"):
		var govde := e.substr(5)
		var parca: Variant = JSON.parse_string(govde) if govde.begins_with("[") else null
		if parca is Array and parca.size() >= 2:
			isim_degistir_ac(String(parca[0]), String(parca[1]))
		else:
			var ayrac := govde.find(":")
			isim_degistir_ac(govde.substr(0, ayrac) if ayrac > 0 else govde, govde.substr(ayrac + 1) if ayrac > 0 else "")
	elif e.begins_with("rol:"):
		rol_degistir_ac(e.substr(4))
	elif e.begins_with("bosver:"):
		bosver(e.substr(7))
	elif e.begins_with("cevap:"):
		cevap_ac(e.substr(6))
	elif e.begins_with("ac:"):
		oturum_ac(e.substr(3), "")
	elif e == "lejant":
		lejant_ac()
	elif e == "puantaj":
		puantaj_ac()
	elif e.begins_with("ekip:"):
		ekip_agaci_ac(e.substr(5))
	elif e.begins_with("kariyer:"):
		var kp := e.substr(8).split(":", true, 1)
		kariyer_ac(kp[1] if kp.size() > 1 else "", kp[0])
	elif e == "kapat":
		kapat()
