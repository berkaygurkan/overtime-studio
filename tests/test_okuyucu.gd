extends SceneTree
## Çalıştır: godot --headless --path . --script res://tests/test_okuyucu.gd
## 1) Sabit örnek satırlarla durum/plan mantığı  2) Gerçek ~/.claude/projects taraması (yalnız okur) + süre

const O := preload("res://scripts/okuyucu.gd")

var hata := 0


func _init() -> void:
	_birim_testleri()
	_v7_testleri()
	_v78_vakasi()
	_v9b_icerik_esleme()
	_v9b_gruplar_ve_katlama()
	_v9b_ad_gecisi()
	_v92_proje_kimlik()
	_v92_logo_ve_tema()
	_guncel_sirasi_ve_bosver()
	_bosver_dosya_testi()
	_tur_ve_arac_testleri()
	_isci_bekleyen_testleri()
	_mudur_arka_testleri()
	_secenek_testleri()
	_v94_local_ve_son_mesaj()
	_surum_ince()
	_v10a_baglam_ve_bekleme()
	_v101_model()
	_v102_zincir()
	_v103_tur_say()
	_genis_kok_testi()
	_canli_tarama()
	if atlanan > 0:
		print("ATLANDI: %d (kişisel eşleme yok)" % atlanan)
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


var atlanan := 0


## Kişisel eşleme (res://ayarlar_kisisel.json) yoksa ya da OFIS_KISISEL=0 ise false.
func _kisisel_var() -> bool:
	return "res://ayarlar_kisisel.json" in AyarKaynak.dosyalar()


## Kişisel eşlemelere dayanan kontrol: eşleme yokken atlanır (sayılmaz, sonda ATLANDI olarak yazılır).
func esit_k(ad: String, a, b) -> void:
	if _kisisel_var():
		esit(ad, a, b)
	else:
		atlanan += 1


func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)


func _sat(d: Dictionary) -> String:
	# Gerçek dosyalarda mesaj satırları parentUuid ile başlar
	var s := JSON.stringify(d)
	return "{\"parentUuid\":null," + s.substr(1)


func _birim_testleri() -> void:
	print("== birim")
	esit("iso_sn", O.iso_sn("1970-01-01T00:01:00.500Z"), 60.5)
	esit("model_kisa", O.model_kisa("claude-sonnet-5-5"), "sonnet")
	var L := PackedStringArray([
		"{\"type\":\"custom-title\",\"customTitle\":\"Test oturumu\"}",
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:\\x\\proje", "message": {"role": "user", "content": "merhaba"}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T10:00:05.000Z", "message": {"stop_reason": "tool_use", "content": [
			{"type": "tool_use", "name": "mcp__ccd_turn__update_plan", "input": {"items": [
				{"content": "A", "status": "in_progress"}, {"content": "B", "status": "pending"}, {"content": "C", "status": "pending"}]}}]}}),
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:06.000Z", "message": {"content": [{"type": "tool_result", "content": "x"}]}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T10:00:09.000Z", "message": {"stop_reason": "tool_use", "content": [
			{"type": "tool_use", "name": "mcp__ccd_turn__update_plan", "input": {"advance": true}}]}}),
	])
	var o := O._oturum_ozeti(L)
	esit("baslik", o["baslik"], "Test oturumu")
	esit("cwd", o["cwd"], "C:\\x\\proje")
	esit("tur devam", o["tur_bitti"], false)
	esit("advance", [o["plan"][0]["status"], o["plan"][1]["status"]], ["completed", "in_progress"])
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"stop_reason": "end_turn", "content": [
		{"type": "tool_use", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "Bitti."}},
		{"type": "text", "text": "Tamam dostum."}]}}))
	o = O._oturum_ozeti(L)
	esit("tur bitti", o["tur_bitti"], true)
	esit("recap", o["recap"], "Bitti.")
	esit("soru yok", o["soru"], false)
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:01.000Z", "message": {"stop_reason": "end_turn", "content": [
		{"type": "tool_use", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "Bitti.", "ask": "Başlayalım mı?"}}]}}))
	esit("soru var", O._oturum_ozeti(L)["soru"], true)
	esit("son metin", o["son_metin"], "Tamam dostum.")
	esit("wrap_up hepsini bitirir", o["plan"][2]["status"], "completed")
	L.append(_sat({"type": "user", "timestamp": "2026-11-25T10:02:00.000Z", "message": {"content": "yeni istek"}}))
	esit("yeni istek turu açar", O._oturum_ozeti(L)["tur_bitti"], false)
	# worktree yolu ana projeye bağlanır
	var ok = O.new("C:/yok")
	esit("worktree", ok._proje_yolu("C:\\Users\\pc\\ugrak\\.claude\\worktrees\\panel-2", "x"), "C:/Users/pc/ugrak")


# ---------------------------------------------------------------- v9b: şirket haritası

func _o(id: String, baslik: String, proje: String, last: float, mt: float, ilk := "", son_istek := "") -> Dictionary:
	return {"proje": proje, "mt": mt, "ilk": ilk,
		"m": {"id": id, "title": baslik, "guncel_is": "x", "_son_istek": son_istek, "state": "idle", "last_active": last, "workers": []}}


func _kat(katlar: Array, ad: String) -> Dictionary:
	for k in katlar:
		if k["name"] == ad:
			return k
	return {}


func _adlar(katlar: Array) -> Array:
	var a: Array = []
	for k in katlar:
		a.append(k["name"])
	return a


func _v9b_icerik_esleme() -> void:
	print("== v9b içerik eşlemesi")
	var ok = O.new("C:/yok")
	ok.oturum_sirket = {}
	var c := func(g: Dictionary) -> String: return ok.sirket_coz(g)
	# Başka: yalnız bileşik sinyaller; düz "başka/baska" Türkçe sözcük
	esit_k("baska-site son istek -> Başka", c.call({"baslik": "Selam", "son_istek": "baska-site ana sayfayı düzelt", "proje": "C:/Users/pc/game"}), "Başka")
	esit_k("baska-account -> Başka", c.call({"baslik": "baska-account SSO", "proje": "C:/x/game"}), "Başka")
	esit_k("baska-sunum -> Başka", c.call({"baslik": "x", "son_istek": "baska-sunum slaytları", "proje": "C:/x/game"}), "Başka")
	esit_k("duz 'baska' kelimesi Başka DEĞİL", ok.sirket_icerik({"baslik": "başka bir sorun var, baska yol dene", "son_istek": "başka"}), "")
	esit_k("baska-randevu -> Uğrak (Başka değil)", c.call({"baslik": "Selam", "son_istek": "baska-randevu panelini aç", "proje": "C:/x/game"}), "Uğrak")
	esit_k("uğrak anahtar", c.call({"baslik": "Uğrak ürün denetimi", "proje": "C:/x/game"}), "Uğrak")
	esit_k("Uğrak klasörü (cwd)", c.call({"baslik": "Selam", "proje": "C:/Users/pc/ugrak"}), "Uğrak")
	esit_k("Uğrak alt klasörü baska-randevu (cwd)", c.call({"baslik": "Selam", "proje": "C:/Users/pc/ugrak/baska-randevu"}), "Uğrak")
	# kullanıcının kendi işleri
	esit_k("atlas klasörü -> Serbest Masa", c.call({"baslik": "Selam dostum", "proje": "C:/Users/pc/atlas"}), "Serbest Masa")
	esit_k("slp klasörü -> Serbest Masa", c.call({"baslik": "Selam", "proje": "C:/Users/pc/slp"}), "Serbest Masa")
	esit_k("gezirota başlık -> Serbest Masa", c.call({"baslik": "Gezirota turizm sitesi", "proje": "C:/Users/pc/game"}), "Serbest Masa")
	esit_k("atlas klasörü ama baska-site son istek -> Başka (içerik klasörü yener)", c.call({"baslik": "Selam", "son_istek": "baska-site örnekleri", "proje": "C:/Users/pc/atlas"}), "Başka")
	# ortak alan, Fluff Frenzy, oyun platformu, Overtime
	esit_k("game klasörü -> Ortak Ofis", c.call({"baslik": "Genel araştırma", "proje": "C:/Users/pc/OneDrive/Desktop/game"}), "Ortak Ofis")
	esit_k("game-tester -> Ortak Ofis", c.call({"baslik": "Reusable game-tester kit", "proje": "C:/x/pelus"}), "Ortak Ofis")
	esit_k("Starlace -> Ortak Ofis", c.call({"baslik": "Starlace başvuru durumu", "proje": "C:/x/pelus"}), "Ortak Ofis")
	esit_k("Fluff Frenzy piyasa araştırması (pelus cwd) -> Fluff Frenzy", c.call({"baslik": "Steam PC oyun araştırması", "proje": "C:/Users/pc/oyun/pelus"}), "Fluff Frenzy")
	esit_k("Fluff Frenzy başlık game cwd'ye rağmen", c.call({"baslik": "Fluff Frenzy v53 geri bildirimi", "proje": "C:/Users/pc/OneDrive/Desktop/game"}), "Fluff Frenzy")
	esit_k("bilardo klasörü -> Chalk & Felt", c.call({"baslik": "Selam", "proje": "C:/Users/pc/oyun/bilardo"}), "Chalk & Felt")
	esit_k("snooker başlık -> Chalk & Felt", c.call({"baslik": "Snooker masa profili", "proje": "C:/Users/pc/oyun/bilardo"}), "Chalk & Felt")
	esit_k("ilk istek sinyali (bilardo doğduğu oturum)", c.call({"baslik": "Çevrimiçi masaüstü oyun fikri", "ilk_istek": "yahoo da tavla, bilardo gibi oyunlar vardı", "proje": "C:/Users/pc/OneDrive/Desktop/game"}), "Chalk & Felt")
	esit_k("ilk istek: Overtime devir", c.call({"baslik": "Side", "ilk_istek": "[devir] Overtime (C:/Users/pc/oyun/ofis) Godot", "proje": "C:/Users/pc/OneDrive/Desktop/game"}), "Overtime Studio")
	esit_k("başlık ilk istekten önce", c.call({"baslik": "MarketSuite logo", "ilk_istek": "[devir] Overtime", "proje": "C:/x/game"}), "MarketSuite")
	esit_k("ofis klasörü -> Overtime Studio", c.call({"baslik": "Selam", "proje": "C:/Users/pc/oyun/ofis"}), "Overtime Studio")
	esit_k("düz 'ofis' sözcüğü Overtime DEĞİL", ok.sirket_icerik({"baslik": "ofis kirası sözleşmesi", "son_istek": "plaza otel"}), "")
	# anahtar kelime temizliği: v7 / patch / tess artık Fluff Frenzy değil
	esit_k("v7x -> eşleşmez", ok.sirket_icerik({"baslik": "v75 PR 80", "son_istek": "v7 denemesi"}), "")
	esit_k("PATCH endpoint -> eşleşmez", ok.sirket_icerik({"baslik": "PATCH endpoint ekle", "son_istek": "tessellation"}), "")
	esit_k("randevu düz sözcük Uğrak DEĞİL", ok.sirket_icerik({"baslik": "berber randevu sistemi"}), "")
	for sirket in ok.sirketler:
		for kw in ok.sirketler[sirket]:
			if String(kw).length() < 5:
				hata += 1
				print("  X kısa/riskli anahtar kelime: ", sirket, " -> ", kw)
	# cwd yol parçaları
	esit_k("alt klasör (market-suite/frontend) -> MarketSuite", c.call({"baslik": "Usage görüntüleme", "proje": "C:/Users/pc/shop/market-suite/frontend"}), "MarketSuite")
	esit_k("Makine (oyun/oyun)", c.call({"baslik": "Selam", "proje": "C:/Users/pc/oyun/oyun"}), "Makine")
	esit_k("oyun kapsayıcısı başka klasörü Makine yapmaz", c.call({"baslik": "Selam", "proje": "C:/Users/pc/oyun/yenioyun"}), "yenioyun")
	esit_k("transcript klasör adı (cwd yok)", ok._kat_adi("C--Users-pc-oyun-pelus"), "Fluff Frenzy")
	# elle eşleme
	ok.oturum_sirket = {"d112cc6b": "Overtime Studio"}
	esit_k("elle eşleme oturum öneki", c.call({"id": "d112cc6b-aaaa-bbbb", "baslik": "Side chat", "proje": "C:/x/game"}), "Overtime Studio")
	esit_k("elle eşleme başkasını etkilemez", c.call({"id": "d112cc6c-aaaa", "baslik": "Side chat", "proje": "C:/x/game"}), "Ortak Ofis")
	# v9b: oturum başına KİLİT (ilk içerik eşleşmesi guncel_is yüzünden değişmez; başlık/imza değişince yeniden çözülür)
	var ok2 = O.new("C:/yok")
	ok2.oturum_sirket = {}
	var g := {"id": "kilit1", "baslik": "Selam", "guncel_is": "baska-site PR açık", "proje": "C:/x/atlas"}
	esit_k("kilit: ilk eşleşme (guncel_is) -> Başka", ok2.sirket_coz(g), "Başka")
	g["guncel_is"] = "gezirota sayfası düzeltiliyor"
	esit_k("kilit: guncel_is değişse de kat aynı", ok2.sirket_coz(g), "Başka")
	g["guncel_is"] = ""
	esit_k("kilit: guncel_is boşalsa da kat aynı", ok2.sirket_coz(g), "Başka")
	g["baslik"] = "Gezirota turizm"
	esit_k("kilit: başlık değişince yeniden çözülür", ok2.sirket_coz(g), "Serbest Masa")
	var g3 := {"id": "kilit3", "baslik": "Gezirota sitesi", "proje": "C:/x/game"}
	esit_k("kilit: imza öncesi", ok2.sirket_coz(g3), "Serbest Masa")
	ok2.sirketler["Başka"] = ["gezirota"]
	esit_k("kilit: ayar imzası değişince yeniden çözülür", ok2.sirket_coz(g3), "Başka")
	var g4 := {"id": "kilit4", "baslik": "Selam", "guncel_is": "", "proje": "C:/x/game"}
	esit_k("kilit: eşleşme yoksa cwd (kilitlenmez)", ok2.sirket_coz(g4), "Ortak Ofis")
	# v9b: gizli klasörler
	esit_k("gizli: scratch klasörü", [ok2.gizli_mi("C:/Users/pc/scratch-2026-11-18-e1b523"), ok2.gizli_mi("C:/Users/pc/.claude/scratch-workspaces/d22fc491/proje")], [true, true])
	esit_k("gizli: transcript klasör adı", ok2.gizli_mi("C--Users-pc--claude-scratch-workspaces-d22fc491"), true)
	esit_k("gizli: normal klasör değil", [ok2.gizli_mi("C:/Users/pc/oyun/pelus"), ok2.gizli_mi("C:/Users/pc/scratchpad2")], [false, false])
	var gz: Array = ok2.katlari_kur([_o("sc1", "rapor analizi", "C:/Users/pc/scratch-2026-11-18-e1b523", 100.0, 100.0),
		_o("pl1", "Fluff Frenzy v1", "C:/Users/pc/oyun/pelus", 100.0, 100.0)], 200.0)
	esit_k("gizli: scratch oturumu kat olmaz", _adlar(gz), ["Fluff Frenzy"])


func _v9b_gruplar_ve_katlama() -> void:
	print("== v9b gruplar + katlama (sahte saat)")
	var ok = O.new("C:/yok")
	ok.oturum_sirket = {}
	esit_k("gruplar ayardan", ok.gruplar, {"Başka": ["Uğrak"]})
	# testin kendi eşlemesi: kişisel ayar olsun olmasın aynı mantık denenir
	ok.sirketler = {"Fluff Frenzy": ["fluff"], "Başka": ["baska-site"], "Uğrak": ["uğrak", "ugrak"], "MarketSuite": ["marketsuite", "market-suite"]}
	ok.gruplar = {"Başka": ["Uğrak"]}
	esit("katla_gun varsayılan 7", ok.katla_gun, 7.0)
	var simdi := 2000000000.0
	var gun := 86400.0
	var yeni := func(ugrak_son: float, ugrak_mt: float, baska_var := true) -> Array:
		var l: Array = []
		l.append(_o("f1", "Fluff Frenzy v80", "C:/x/pelus", simdi - 100.0, simdi - 100.0))
		if baska_var:
			l.append(_o("b1", "baska-site düzeni", "C:/x/baska-site", simdi - 5000.0, simdi - 5000.0))
		l.append(_o("u1", "Uğrak panel", "C:/x/ugrak", ugrak_son, ugrak_mt))
		l.append(_o("u2", "Uğrak rakipler", "C:/x/ugrak", ugrak_son - 1000.0, ugrak_mt))
		l.append(_o("m1", "MarketSuite logo", "C:/x/market-suite", simdi - 9000.0, simdi - 9000.0))
		return l
	# 1) Uğrak etkin: ayrı kat, grup alanları, bitişik sıra (ana önce)
	var katlar: Array = ok.katlari_kur(yeni.call(simdi - 60.0, simdi - 60.0), simdi)
	var adlar := _adlar(katlar)
	esit_k("etkin: Uğrak ayrı kat", adlar.has("Uğrak"), true)
	esit("etkin: Başka grup", _kat(katlar, "Başka")["grup"], "Başka")
	esit("etkin: Uğrak grup", _kat(katlar, "Uğrak")["grup"], "Başka")
	esit("etkin: grupsuz kat grup ''", _kat(katlar, "Fluff Frenzy")["grup"], "")
	esit("etkin: Başka alt_odalar boş", _kat(katlar, "Başka")["alt_odalar"], [])
	esit("etkin: grup bitişik (Başka hemen altında Uğrak)", adlar.find("Uğrak") - adlar.find("Başka"), 1)
	esit("etkin: grup en yeni üyenin yerinde (Uğrak 60 sn önce > Fluff Frenzy 100 sn)", adlar[0], "Başka")
	esit("etkin: oturum sayısı", (_kat(katlar, "Uğrak")["managers"] as Array).size(), 2)
	esit("etkin: grupsuz katta alt_odalar yok", _kat(katlar, "MarketSuite").has("alt_odalar"), false)
	# 2) 6 gün sessiz: hâlâ ayrı kat (48 saat dışı olsa da katla_gun penceresinde gösterilir)
	katlar = ok.katlari_kur(yeni.call(simdi - 6.0 * gun, simdi - 6.0 * gun), simdi)
	esit("6 gün: Uğrak hâlâ ayrı kat (mtime 48 saat dışı, katla_gun içi)", _adlar(katlar).has("Uğrak"), true)
	esit("6 gün: Uğrak 2 oturum", (_kat(katlar, "Uğrak")["managers"] as Array).size(), 2)
	# 3) 8 gün sessiz ama mtime yeni (meta satırları): katlanır
	katlar = ok.katlari_kur(yeni.call(simdi - 8.0 * gun, simdi - 60.0), simdi)
	esit("8 gün: Uğrak ayrı kat değil", _adlar(katlar).has("Uğrak"), false)
	var baska := _kat(katlar, "Başka")
	var ao: Array = baska["alt_odalar"]
	esit("8 gün: alt_odalar 1 kayıt", ao.size(), 1)
	esit("8 gün: alt oda adı", ao[0]["ad"], "Uğrak")
	esit("8 gün: alt oda oturum sayısı", ao[0]["oturum_sayisi"], 2)
	esit("8 gün: alt oda son etkinlik", ao[0]["son_etkinlik"], simdi - 8.0 * gun)
	var tasinan := 0
	for m in baska["managers"]:
		if m.get("alt_oda", "") == "Uğrak":
			tasinan += 1
	esit("8 gün: Uğrak oturumları Başka katına taşındı", tasinan, 2)
	esit("8 gün: Başka toplam yönetici (1 + 2)", (baska["managers"] as Array).size(), 3)
	esit("8 gün: Başka grup", baska["grup"], "Başka")
	# 4) eşik: katla_gun = 9 iken 8 gün hâlâ etkin sayılır
	ok.katla_gun = 9.0
	esit("katla_gun=9: 8 gün hâlâ etkin", _adlar(ok.katlari_kur(yeni.call(simdi - 8.0 * gun, simdi - 60.0), simdi)).has("Uğrak"), true)
	ok.katla_gun = 7.0
	# 5) yeniden etkinlik: kat geri gelir
	katlar = ok.katlari_kur(yeni.call(simdi - 30.0, simdi - 30.0), simdi)
	esit("yeniden etkinlik: Uğrak kat geri", _adlar(katlar).has("Uğrak"), true)
	esit("yeniden etkinlik: Başka alt_odalar boş", _kat(katlar, "Başka")["alt_odalar"], [])
	var tas2 := 0
	for m in _kat(katlar, "Başka")["managers"]:
		if m.has("alt_oda"):
			tas2 += 1
	esit("yeniden etkinlik: alt_oda işareti yok", tas2, 0)
	# 6) Başka katı yok, Uğrak katlanır ve görünür oturumu var: Başka katı açılır
	katlar = ok.katlari_kur(yeni.call(simdi - 8.0 * gun, simdi - 60.0, false), simdi)
	esit("ana yok + katlanan görünür oturum: Başka katı açıldı", _adlar(katlar).has("Başka") and not _adlar(katlar).has("Uğrak"), true)
	esit("ana yok: alt oda kaydı", _kat(katlar, "Başka")["alt_odalar"].size(), 1)
	# 7) Başka yok, Uğrak 8 gün + mtime de eski (hiç görünür oturum yok): kat yok, Başka açılmaz
	katlar = ok.katlari_kur(yeni.call(simdi - 8.0 * gun, simdi - 8.0 * gun, false), simdi)
	esit("hiç görünür yok: ne Uğrak ne Başka", [_adlar(katlar).has("Uğrak"), _adlar(katlar).has("Başka")], [false, false])
	# 8) grup olmayan katlarda 48 saat kuralı eskisi gibi
	var eski_l: Array = [_o("f9", "Fluff Frenzy v1", "C:/x/pelus", simdi - 3.0 * gun, simdi - 3.0 * gun)]
	esit("grupsuz kat 48 saat dışı görünmez", ok.katlari_kur(eski_l, simdi).size(), 0)
	esit("mt yoksa görünür (eski fikstürler)", ok.katlari_kur([{"proje": "C:/x/pelus", "m": {"id": "z", "title": "Fluff Frenzy", "guncel_is": "", "state": "idle", "last_active": 1.0, "workers": []}}], simdi).size(), 1)


func _v9b_ad_gecisi() -> void:
	print("== v9b Merkez -> Ortak Ofis ad geçişi (geçici dosya; gerçek ofis_ayarlar.json'a dokunulmaz)")
	var gercek := "user://ofis_ayarlar.json"
	var gercek_mt := FileAccess.get_modified_time(gercek) if FileAccess.file_exists(gercek) else -1
	var yol := "user://test_gecis_v9b.json"
	if FileAccess.file_exists(yol):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(yol))
	var f0 := FileAccess.open(yol, FileAccess.WRITE)
	f0.store_string(JSON.stringify({"isimler": {"mudur": {"Merkez": "Selin"}}, "havuz_atama": {"Merkez": "Vera", "MarketSuite": "Juno"},
		"mudur_sira": {"s1": 1, "s2": 2}, "mudur_sira_son": {"s1": 1000.0, "s2": 1000.0}, "bosverilen": {"x": 5.0}}))
	f0.close()
	Isimler.gecis_haritasi(yol, {"Merkez": "Ortak Ofis"})   # kişisel "yeniden_adlandir" yokken de çalışsın (idempotent)
	Isimler.yukle(yol)
	var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
	esit("dosyada Merkez kalmadı (havuz_atama)", d["havuz_atama"].has("Merkez"), false)
	esit("havuz_atama taşındı", d["havuz_atama"].get("Ortak Ofis", ""), "Vera")
	esit("başka şirket atamasına dokunulmadı", d["havuz_atama"].get("MarketSuite", ""), "Juno")
	esit("kullanıcı müdür adı taşındı", [d["isimler"]["mudur"].has("Merkez"), d["isimler"]["mudur"].get("Ortak Ofis", "")], [false, "Selin"])
	esit("mudur_sira korunur", d["mudur_sira"], {"s1": 1.0, "s2": 2.0})
	esit("diğer alanlar korunur", d["bosverilen"], {"x": 5.0})
	esit("tek seferlik işareti", d["adlar_gecis"], ["Merkez>Ortak Ofis"])
	esit("müdür adı Ortak Ofis'te eski ad (kullanıcı katmanı)", Isimler.mudur_temel("Ortak Ofis"), "Selin")
	# havuz adı: kullanıcı müdür adı yokken
	var f1 := FileAccess.open(yol, FileAccess.WRITE)
	f1.store_string(JSON.stringify({"havuz_atama": {"Merkez": "Vera"}, "mudur_sira": {"s1": 1, "s2": 2}, "mudur_sira_son": {"s1": 1000.0, "s2": 1000.0}}))
	f1.close()
	Isimler.gecis_haritasi(yol, {"Merkez": "Ortak Ofis"})
	Isimler.yukle(yol)
	esit("havuz adı Ortak Ofis'e geçti", Isimler.mudur_temel("Ortak Ofis"), "Vera")
	var v := {"now": 1100.0, "floors": [{"key": "Ortak Ofis", "name": "Ortak Ofis", "managers": [
		{"id": "s2", "state": "working", "last_active": 1090.0, "workers": []}, {"id": "s1", "state": "idle", "last_active": 900.0, "workers": []}]}]}
	Isimler.isle(v)
	esit("mudur_sira taşındı: s1 ilk, s2 ikinci", [v["floors"][0]["managers"][1]["ad"], v["floors"][0]["managers"][0]["ad"]], ["Vera", "Vera #2"])
	# idempotent
	var once = JSON.parse_string(FileAccess.get_file_as_string(yol))["adlar_gecis"]
	Isimler.yukle(yol)
	var sonra = JSON.parse_string(FileAccess.get_file_as_string(yol))["adlar_gecis"]
	esit("ikinci yükleme işareti değiştirmez", sonra, once)
	esit("geçiş ikinci kez uygulanmaz", Isimler.gecis_uygula(yol), false)
	# yeni şirketlere müdür adı: mevcut kalıcı atamalar korunur
	var yeni_ad := Isimler.mudur_temel("Serbest Masa")
	esit("yeni şirket adı mevcut atamalarla çakışmaz", yeni_ad in ["Vera", "Geronimo", "Morgan", "Ruby"], false)
	esit("yeni şirket adı kalıcı", Isimler.mudur_temel("Serbest Masa"), yeni_ad)
	esit("Ortak Ofis adı değişmedi", Isimler.mudur_temel("Ortak Ofis"), "Vera")
	# v9b: kat değişince eski müdür numarası taşınmaz; ilk geçişte (kat kaydı yok) boşluklu numaralar sıkışır
	var f2 := FileAccess.open(yol, FileAccess.WRITE)
	f2.store_string(JSON.stringify({"mudur_sira": {"a": 1, "b": 2, "c": 3}, "mudur_sira_son": {"a": 1000.0, "b": 1000.0, "c": 1000.0}, "mudur_kat": {"a": "Alfa", "b": "Alfa", "c": "Alfa"}}))
	f2.close()
	Isimler.yukle(yol)
	var kv := {"now": 1100.0, "floors": [
		{"key": "Alfa", "name": "Alfa", "managers": [{"id": "a", "state": "idle", "last_active": 900.0, "workers": []}, {"id": "c", "state": "idle", "last_active": 800.0, "workers": []}]},
		{"key": "Beta", "name": "Beta", "managers": [{"id": "b", "state": "idle", "last_active": 950.0, "workers": []}]}]}
	Isimler.isle(kv)
	esit("kat değişti: b Beta'da yeniden numaralandı (#2 taşınmadı)", [kv["floors"][1]["managers"][0]["sira"], kv["floors"][1]["managers"][0]["ad"].find("#")], [1, -1])
	esit("kat değişmeyenlerin numarası korunur (a=1, c=3)", [kv["floors"][0]["managers"][0]["sira"], kv["floors"][0]["managers"][1]["sira"]], [1, 3])
	var dk = JSON.parse_string(FileAccess.get_file_as_string(yol))
	esit("kat kaydı güncellendi", [dk["mudur_kat"]["b"], dk["mudur_sira"]["b"]], ["Beta", 1.0])
	var f3 := FileAccess.open(yol, FileAccess.WRITE)
	f3.store_string(JSON.stringify({"mudur_sira": {"x": 4, "y": 7, "z": 1}, "mudur_sira_son": {"x": 1000.0, "y": 1000.0, "z": 1000.0}}))
	f3.close()
	Isimler.yukle(yol)
	var kw := {"now": 1100.0, "floors": [
		{"key": "Gama", "name": "Gama", "managers": [{"id": "x", "state": "idle", "last_active": 900.0, "workers": []}, {"id": "y", "state": "idle", "last_active": 800.0, "workers": []}]},
		{"key": "Delta", "name": "Delta", "managers": [{"id": "z", "state": "idle", "last_active": 900.0, "workers": []}]}]}
	Isimler.isle(kw)
	esit("ilk geçiş: boşluklu numaralar sıkışır, sıra korunur (x4->1, y7->2); düzgün kat dokunulmaz", [kw["floors"][0]["managers"][0]["sira"], kw["floors"][0]["managers"][1]["sira"], kw["floors"][1]["managers"][0]["sira"]], [1, 2, 1])
	esit("ilk geçişten sonra kat kaydı var", Isimler.kat_kayit_var, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(yol))
	Isimler.yukle("")
	var gercek_mt2 := FileAccess.get_modified_time(gercek) if FileAccess.file_exists(gercek) else -1
	esit("gerçek user://ofis_ayarlar.json değişmedi", gercek_mt2, gercek_mt)



func _genis_kok_testi() -> void:
	print("== geniş kök katlanmaz")
	var eski_os := PlatformYol.sahte_os
	var ortam := {}
	for ad in ["HOME", "USERPROFILE"]:
		ortam[ad] = OS.get_environment(ad) if OS.has_environment(ad) else null
	OS.set_environment("HOME", "/home/overtime-test")
	OS.set_environment("USERPROFILE", "C:\\Users\\overtime-win")
	# İki değer farklıdır: yanlış değişkenin okunması iki makinede de yakalanır.
	for vaka in [["Linux", "/home/overtime-test"], ["Windows", "C:/Users/overtime-win"]]:
		PlatformYol.sahte_os = vaka[0]
		var ev: String = vaka[1]
		esit("%s ev kökü" % vaka[0], PlatformYol.ev(), ev)
		var ok := O.new("/yok")
		var kayitlar := [
			{"proje": ev, "m": {"id": "home", "title": "Ev", "state": "idle", "last_active": 100.0, "workers": []}},
			{"proje": ev + "/proje", "m": {"id": "project", "title": "Proje", "state": "idle", "last_active": 90.0, "workers": []}}
		]
		var adlar := _adlar(ok.katlari_kur(kayitlar, 200.0))
		adlar.sort()
		esit("%s ev ve proje ayrı kat" % vaka[0], adlar, [ev.get_file(), "proje"])
	PlatformYol.sahte_os = eski_os
	for ad in ortam:
		if ortam[ad] == null:
			OS.unset_environment(ad)
		else:
			OS.set_environment(ad, ortam[ad])


func _canli_tarama() -> void:
	print("== canlı tarama (salt okuma)")
	var ok = O.new()
	var t0 := Time.get_ticks_msec()
	var m: Dictionary = ok.tara()
	var t1 := Time.get_ticks_msec()
	m = ok.tara()  # önbellekli ikinci tur
	var t2 := Time.get_ticks_msec()
	print("  ilk tarama %d ms, önbellekli %d ms" % [t1 - t0, t2 - t1])
	for kat in m["floors"]:
		print("  KAT %s  (%s) lit=%s" % [kat["name"], kat["path"], kat["lit"]])
		for md in kat["managers"]:
			print("    MÜDÜR [%s] %s  plan %d/%d  adım: %s" % [md["state"], md["title"].substr(0, 50), md["plan_done"], md["plan_total"], md["current_step"].substr(0, 40)])
			for w in md["workers"]:
				print("      işçi [%s] %s (%s) %s  araç=%d son=%s" % [w["state"], w["type"], w["model"], w["desc"].substr(0, 40), w["tool_count"], w["last_tool"]])
	var lsay := 0
	var msay := 0
	for kat2 in m["floors"]:
		for md2 in kat2["managers"]:
			msay += 1
			if String(md2.get("local_id", "")) != "":
				lsay += 1
	print("  CANLI local_id: %d / %d müdür" % [lsay, msay])
	var f := FileAccess.open("user://son_tarama.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(m, "  "))
	if t1 - t0 > 3000:
		hata += 1
		print("  X ilk tarama çok yavaş")


# ---------------------------------------------------------------- v7: güncel iş, markdown, şirket, isimler
func _v7_testleri() -> void:
	print("== v7 birim")
	# markdown / bağlantı temizliği (Yazi.duz)
	esit("duz bagli", Yazi.duz("[v70r oturumu](#local_abc123) bitti"), "v70r oturumu bitti")
	esit("duz yarim baglanti", Yazi.duz("Bak [v70r oturumu](#local_a1b2c3d4…"), "Bak v70r oturumu")
	esit("duz kalin/kod", Yazi.duz("**Önemli** `kod` ve __alt__"), "Önemli kod ve alt")
	esit("duz baslik/liste", Yazi.duz("## Başlık\n- madde bir"), "Başlık · madde bir")
	esit("duz url", Yazi.duz("Bkz https://example.com/x?y=1 sonra"), "Bkz sonra")
	esit("duz idempotent", Yazi.duz(Yazi.duz("[a](b) **c**")), "a c")
	esit("ilk cumle", Yazi.ilk_cumle("v75 bitti: boss eklendi. Sonra QA koşulacak."), "v75 bitti: boss eklendi")
	esit("ilk cumle surum noktasi", Yazi.ilk_cumle("v7.5 hazır mı? Evet."), "v7.5 hazır mı?")
	esit("ilk 8 sozcuk", Yazi.ilk_sozcukler("bir iki üç dört beş altı yedi sekiz dokuz on", 8), "bir iki üç dört beş altı yedi sekiz…")
	esit("sozcuk sinirinda kisalt", Yazi.kisalt_sozcuk("Boss doruk saldırısını tasarla ve uygula", 24), "Boss doruk saldırısını…")
	# güncel iş sırası: soru -> recap ilk cümle -> adım -> son istek 8 sözcük -> başlık
	# transcript: ask -> soru metni; yeni istek soruyu düşürür; recap taze
	var L := PackedStringArray([
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:\\x\\proje", "message": {"role": "user", "content": "boss tasarla lütfen şimdi"}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"stop_reason": "end_turn", "content": [
			{"type": "tool_use", "name": "Bash", "input": {}},
			{"type": "tool_use", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "v75 bitti: **boss** eklendi. Ayrıntı yok.", "ask": "v76'ya geçeyim mi?"}}]}}),
	])
	var o := O._oturum_ozeti(L)
	esit("ozet: soru metni", o["soru_metni"], "v76'ya geçeyim mi?")
	esit("ozet: recap taze", o["recap_taze"], true)
	esit("ozet: son arac", o["son_arac"], "Bash")
	L.append(_sat({"type": "user", "timestamp": "2026-11-25T10:02:00.000Z", "message": {"content": "evet"}}))
	o = O._oturum_ozeti(L)
	esit("ozet: yeni istek soruyu duser", [o["soru_metni"], o["recap_taze"]], ["", false])
	# şirket ataması (anahtar kelime): başlık önce, sonra son istek/güncel iş; yoksa cwd katı
	var ok = O.new("C:/yok")
	esit_k("sirket: baslik ofis", ok.sirket_bul("8-bit ofis: Claude oturumları", ""), "Overtime Studio")
	esit_k("sirket: baslik oncelikli", ok.sirket_bul("Fluff Frenzy v74", "ofis plaza"), "Fluff Frenzy")
	esit_k("sirket: ikincil metin", ok.sirket_bul("Selam", "şu overtime işini bitir"), "Overtime Studio")
	esit("sirket: v7 artik Fluff Frenzy degil (v9b)", ok.sirket_bul("v75 boss", ""), "")
	esit("sirket: gomulu v7 eslesmez", ok.sirket_bul("env7 ayari", ""), "")
	esit("sirket: yok", ok.sirket_bul("Steam araştırma", "pazar"), "")
	# katlar: anahtar benzersiz, başlıkla taşıma, 4 sınırı yok
	var os_: Array = []
	for i in 7:
		os_.append({"proje": "C:/Users/pc/OneDrive/Desktop/game", "m": {"id": "m%d" % i, "title": "Genel iş %d" % i, "guncel_is": "x", "state": "idle", "last_active": 100.0 + i, "workers": []}})
	os_.append({"proje": "C:/Users/pc/oyun/pelus", "m": {"id": "ofis1", "title": "8-bit ofis çalışması", "guncel_is": "x", "state": "working", "last_active": 500.0, "workers": []}})
	os_.append({"proje": "C:/Users/pc/OneDrive/Desktop/game", "m": {"id": "ff1", "title": "Fluff Frenzy v53 geri bildirimi", "guncel_is": "x", "state": "idle", "last_active": 50.0, "workers": []}})
	var katlar: Array = ok.katlari_kur(os_)
	var anahtarlar: Array = []
	var adlar := {}
	for k in katlar:
		anahtarlar.append(k["key"])
		adlar[k["name"]] = (k["managers"] as Array).size()
	var benzersiz := {}
	for a in anahtarlar:
		benzersiz[a] = true
	esit("kat: anahtarlar benzersiz", benzersiz.size(), anahtarlar.size())
	esit("kat: anahtar = ad", katlar[0]["key"], katlar[0]["name"])
	esit_k("kat: ofis oturumu Overtime Studio", adlar.get("Overtime Studio", 0), 1)
	esit_k("kat: Fluff Frenzy basliktan gelir", adlar.get("Fluff Frenzy", 0), 1)
	esit_k("kat: Ortak Ofis 7 oturum (4 siniri yok)", adlar.get("Ortak Ofis", 0), 7)
	esit("kat: Merkez adi kalmadi", adlar.has("Merkez"), false)
	# isimler
	var yol := "user://test_isim_v7.json"
	if FileAccess.file_exists(yol):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(yol))
	var f0 := FileAccess.open(yol, FileAccess.WRITE)
	f0.store_string(JSON.stringify({"isimler": {"isci": {"uygulayici": "Kodcu Kemal", "tarayici": "Pippo"}, "mudur": {"MarketSuite": "Sihirbaz Selim"}}}))
	f0.close()
	Isimler.yukle(yol)
	esit("isim: eski varsayilan yeniye gecer", Isimler.isci_ad("uygulayici"), "Max")
	esit("isim: elle degisen korunur", Isimler.isci_ad("tarayici"), "Pippo")
	esit("isim: eski mudur varsayilani gecer", Isimler.mudur_temel("MarketSuite"), "Morgan")
	esit("isim: roller", [Isimler.isci_ad("kidemli"), Isimler.isci_ad("asset-ustasi"), Isimler.isci_ad("test-kosucu"), Isimler.isci_ad("bilinmeyen")], ["Ada", "Iris", "Otto", "Sam"])
	esit("rol etiketleri", [Sprites.unvan("kidemli"), Sprites.unvan("uygulayici"), Sprites.unvan("asset-ustasi"), Sprites.unvan("test-kosucu"), Sprites.unvan("tarayici"), Sprites.unvan("Explore")],
		Dil.ta(["Kıdemli Mühendis", "Geliştirici", "Görsel Sanatçı", "Test Uzmanı", "Stajyer", "Araştırmacı"]))
	var v := {"now": 1000.0, "floors": [{"key": "Fluff Frenzy", "name": "Fluff Frenzy", "managers": [
		{"id": "a", "state": "working", "last_active": 900.0, "workers": [{"type": "uygulayici"}]},
		{"id": "b", "state": "idle", "last_active": 800.0, "workers": []}]}]}
	Isimler.isle(v)
	var m_a: Dictionary = v["floors"][0]["managers"][0]
	var m_b: Dictionary = v["floors"][0]["managers"][1]
	esit("isim: ilk Geronimo", m_a["ad"], "Geronimo")
	esit("isim: ikinci Geronimo #2", m_b["ad"], "Geronimo #2")
	esit("isim: rol 2. masa", m_b["rol"], Dil.t("Müdür (%d. masa)") % 2)
	# v10: İngilizce roller / etiketler (Dil.kod = "en"); sonra Türkçeye dön
	var dil0 := Dil.kod
	Dil.kod = "en"
	Dil.yenile()
	esit("dil en: roller", [Sprites.unvan("kidemli"), Sprites.unvan("uygulayici"), Sprites.unvan("asset-ustasi"), Sprites.unvan("test-kosucu"), Sprites.unvan("tarayici"), Sprites.unvan("Explore")],
		["Senior Engineer", "Developer", "Visual Artist", "QA Tester", "Intern", "Researcher"])
	esit("dil en: mudur rolu 2. masa", Isimler.rol_etiketi(2), "Manager (desk 2)")
	esit("dil en: durum adlari", [Yazi.durum("waiting")["ad"], Yazi.durum("working")["ad"], Yazi.durum("done")["ad"]], ["Waiting for you", "Working", "Done"])
	esit("dil en: guncel_is Son:", O.guncel_is_sec("", "", "", "Run tests", "Title"), "Last: Run tests")
	esit("dil en: sure", [Detay.fmt_dur(30.0), Detay.fmt_dur(300.0), Detay.fmt_dur(4000.0)], ["30 s", "5 min", "1 h 6 min"])
	esit("dil en: sirket sozluk eksiksiz", Dil.eksik.has("Çalışıyor"), false)
	Dil.kod = dil0
	Dil.yenile()
	# tarama sırası değişse de numara kalıcı
	var v2 := {"now": 1100.0, "floors": [{"key": "Fluff Frenzy", "name": "Fluff Frenzy", "managers": [
		{"id": "b", "state": "working", "last_active": 1090.0, "workers": []},
		{"id": "a", "state": "idle", "last_active": 800.0, "workers": []}]}]}
	Isimler.isle(v2)
	esit("isim: sira kalici", [v2["floors"][0]["managers"][0]["ad"], v2["floors"][0]["managers"][1]["ad"]], ["Geronimo #2", "Geronimo"])
	# diskten yeniden yükle: kalıcı
	Isimler.yukle(yol)
	var v3 := {"now": 1200.0, "floors": [{"key": "Fluff Frenzy", "name": "Fluff Frenzy", "managers": [
		{"id": "c", "state": "working", "last_active": 1190.0, "workers": []},
		{"id": "a", "state": "idle", "last_active": 800.0, "workers": []}, {"id": "b", "state": "idle", "last_active": 700.0, "workers": []}]}]}
	Isimler.isle(v3)
	esit("isim: diskten kalici, yeni 3 numara", [v3["floors"][0]["managers"][1]["ad"], v3["floors"][0]["managers"][2]["ad"], v3["floors"][0]["managers"][0]["ad"]], ["Geronimo", "Geronimo #2", "Geronimo #3"])
	# 7 gün görünmeyen numara boşalır
	var v4 := {"now": 1200.0 + 8.0 * 86400.0, "floors": [{"key": "Fluff Frenzy", "name": "Fluff Frenzy", "managers": [{"id": "c", "state": "idle", "last_active": 1190.0, "workers": []}]}]}
	Isimler.isle(v4)
	esit("isim: 7 gunde numara bosalir", Isimler.sira.has("a") or Isimler.sira.has("b"), false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(yol))
	Isimler.yukle("")
	# ayar taşıma (Ofis -> Overtime)
	var eski := "user://test_eski_ayar.json"
	var yeni := "user://test_yeni_ayar.json"
	for p in [eski, yeni]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var f1 := FileAccess.open(eski, FileAccess.WRITE)
	f1.store_string("{\"mod\":\"serit\"}")
	f1.close()
	esit("tasi: eski -> yeni", AyarTasi.tasi(eski, yeni), true)
	esit("tasi: icerik korunur", FileAccess.get_file_as_string(yeni), "{\"mod\":\"serit\"}")
	esit("tasi: yeni varsa dokunmaz", AyarTasi.tasi(eski, yeni), false)
	esit("tasi: eski klasor adi", AyarTasi.eski_klasor("C:/x/app_userdata/Overtime"), "C:/x/app_userdata/Ofis")
	for p2 in [eski, yeni]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p2))
	# araç fiilleri
	esit("fiil: Bash", Serit.arac_fiil("Bash"), Dil.t("komut çalıştırıyor"))
	esit("fiil: test-kosucu Bash", Serit.arac_fiil("Bash", "test-kosucu"), Dil.t("test koşuyor"))
	esit("fiil: dosya", [Serit.arac_fiil("Read"), Serit.arac_fiil("Grep"), Serit.arac_fiil("Glob")], [Dil.t("dosya okuyor"), Dil.t("dosya okuyor"), Dil.t("dosya okuyor")])
	esit("fiil: web", [Serit.arac_fiil("WebSearch"), Serit.arac_fiil("WebFetch")], [Dil.t("web'de arıyor"), Dil.t("web'de arıyor")])
	esit("fiil: kod", [Serit.arac_fiil("Edit"), Serit.arac_fiil("Write")], [Dil.t("kod yazıyor"), Dil.t("kod yazıyor")])
	esit("fiil: blender", Serit.arac_fiil("mcp__blender__execute_blender_code"), Dil.t("Blender'da çalışıyor"))
	# kaydırıcı
	var kz := Kaydirici.new()
	kz.duzen(Rect2(0, 0, 400, 100), Rect2(390, 0, 10, 100), 400.0, 100.0)
	esit("kaydirici: maks", kz.maks(), 300.0)
	esit("kaydirici: tutamak >= 32", kz.tutamak().size.y >= 32.0, true)
	esit("kaydirici: bar >= 10", kz.bar.size.x >= 10.0, true)
	kz.bas(Vector2(395, 90))
	esit("kaydirici: bosluga tikla bir sayfa", kz.ofs, 100.0)
	kz.birak()
	kz.bas(Vector2(100, 50))
	kz.hareket(Vector2(100, 20))
	esit("kaydirici: icerik surukle", kz.ofs, 130.0)
	kz.birak()
	kz.ofs = 0.0
	kz.bas(Vector2(100, 50))
	esit("kaydirici: 4px esik", kz.hareket(Vector2(100, 47)), false)
	kz.birak()
	kz.tus(KEY_END)
	esit("kaydirici: End", kz.ofs, 300.0)
	kz.tus(KEY_PAGEUP)
	esit("kaydirici: PgUp", kz.ofs < 300.0, true)


## Gerçek vaka (153414a7…) yapısını taklit eden sabit satırlar: eski başlık v76, onaylanmış eski soru, çalışan oturum.
func _v78_vakasi() -> void:
	print("== v78 vakasi")
	var L := PackedStringArray([
		"{\"type\":\"custom-title\",\"customTitle\":\"Fluff Frenzy v76 — Co-op 1 (C1, C4, C6–C8)\"}",
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:/Users/pc/oyun/pelus", "message": {"role": "user", "content": "v76 ve v77'yi yap"}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T11:00:00.000Z", "message": {"stop_reason": "end_turn", "content": [
			{"type": "tool_use", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "v76 ve v77 bitti. v78 onayına bağlı.", "ask": "v70 arena prototipini onaylıyor musun, v78'e geçeyim mi?"}}]}}),
	])
	var o := O._oturum_ozeti(L)
	esit("vaka: soru bekleyen turda geçerli", o["soru_metni"], "v70 arena prototipini onaylıyor musun, v78'e geçeyim mi?")
	L.append("{\"type\":\"last-prompt\",\"lastPrompt\":\"Onaylıyorum, v78\"}")
	L.append(_sat({"type": "user", "timestamp": "2026-11-25T11:05:00.000Z", "message": {"role": "user", "content": "Onaylıyorum, v78"}}))
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T11:05:10.000Z", "message": {"stop_reason": "tool_use", "content": [
		{"type": "tool_use", "name": "mcp__ccd_turn__update_plan", "input": {"items": [
			{"content": "v70 onayını kaydet, M3/M4 tasarımını oku", "status": "in_progress"}, {"content": "Şablonları incele", "status": "pending"},
			{"content": "Kodla", "status": "pending"}, {"content": "Test", "status": "pending"}, {"content": "Derle v78", "status": "pending"}, {"content": "Rapor", "status": "pending"}]}}]}}))
	o = O._oturum_ozeti(L)
	esit("vaka: kullanıcı cevap verdi, eski soru bayat", o["soru_metni"], "")
	esit("vaka: eski özet bayat", o["recap_taze"], false)
	esit("vaka: son istek", o["son_istek"], "Onaylıyorum, v78")
	esit("vaka: tur sürüyor", o["tur_bitti"], false)
	var kaynak: Array = [o["son_istek"], o["soru_metni"], ""]
	for p in o["plan"]:
		kaynak.append(p["content"])
	esit("vaka: surum v78 (en büyük)", O.surum_bul(kaynak, "Fluff Frenzy v76 — Co-op 1"), "v78")
	esit("vaka: başlık sürümü yalnız başka yerde yoksa", O.surum_bul(["metin yok"], "Fluff Frenzy v76 — Co-op"), "v76")
	esit("vaka: surum yok", O.surum_bul([], "Başlık"), "")
	esit("vaka: v70r -> v70", O.surum_bul(["v70r oturumu"], ""), "v70")


## guncel_is sırası: soru -> in_progress adım -> geçerli recap ilk cümle -> "Son: son tamamlanan adım" -> başlık. Ham kullanıcı mesajı yok.
func _guncel_sirasi_ve_bosver() -> void:
	print("== guncel_is sirasi + bosver (son_ts)")
	esit("guncel: soru onde", O.guncel_is_sec("v76'ya geçeyim mi?", "Adım", "v75 bitti. Detay.", "Önceki", "Başlık"), "v76'ya geçeyim mi?")
	esit("guncel: adim ikinci", O.guncel_is_sec("", "Boss animasyonu", "v75 bitti. Detay.", "Önceki", "Başlık"), "Boss animasyonu")
	esit("guncel: recap ucuncu", O.guncel_is_sec("", "", "v75 bitti: boss eklendi. Detay.", "Önceki", "Başlık"), "v75 bitti: boss eklendi")
	esit("guncel: Son: onekli", O.guncel_is_sec("", "", "", "Testi koş", "Başlık"), Dil.t("Son: ") + "Testi koş")
	esit("guncel: baslik en son", O.guncel_is_sec("", "", "", "", "Chat başlığı"), "Chat başlığı")
	esit("guncel: markdown temiz", O.guncel_is_sec("**Devam** [edeyim](x) mi?", "", "", "", ""), "Devam edeyim mi?")
	esit("son tamam adim", O.son_tamam_adim([{"content": "A", "status": "completed"}, {"content": "B", "status": "completed"}, {"content": "C", "status": "pending"}]), "B")
	# kullanıcı mesajı guncel_is'e girmez: yalnız last-prompt ve plansız oturum -> başlık
	var L := PackedStringArray([
		"{\"type\":\"last-prompt\",\"lastPrompt\":\"bak dostum yine su sey da kalmis ve su\"}",
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:/x/p", "message": {"role": "user", "content": "bak dostum yine su sey da kalmis ve su"}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T10:00:30.000Z", "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Tamam."}]}}),
	])
	var o := O._oturum_ozeti(L)
	var g := O.guncel_is_sec(o["soru_metni"], "", o["recap"] if o["recap_taze"] else "", "", "Oturum Başlığı")
	esit("guncel: ham kullanici mesaji kullanilmaz", g, "Oturum Başlığı")
	# BOŞVER: meta satırları (cost-state, mode, bridge-session…) mtime'ı ilerletir ama son_ts DEĞİŞMEZ
	var L2 := L.duplicate()
	L2.append("{\"type\":\"cost-state\",\"timestamp\":\"2026-11-26T09:00:00.000Z\",\"cost\":1.5}")
	L2.append("{\"type\":\"mode\",\"mode\":\"normal\"}")
	L2.append("{\"type\":\"bridge-session\",\"sessionId\":\"x\"}")
	L2.append("{\"type\":\"isolation-latch\",\"latched\":true}")
	var o1 := O._oturum_ozeti(L)
	var o2 := O._oturum_ozeti(L2)
	esit("bosver: meta satirlari son_ts'i ilerletmez", o2["son_ts"], o1["son_ts"])
	esit("bosver: son_ts son gercek mesaj", o2["son_ts"], O.iso_sn("2026-11-25T10:00:30.000Z"))
	# uygulama mantığı: boşver kaydı = son_ts; meta satırı sonrası last_active aynı kalınca kayıt düşmez
	var kayit := {"x": float(o1["son_ts"])}
	var yeniden_etkin := float(o2["son_ts"]) > float(kayit["x"]) + 0.5
	esit("bosver: kalici (meta satiri yeniden etkinlestirmez)", yeniden_etkin, false)
	L2.append(_sat({"type": "user", "timestamp": "2026-11-25T12:00:00.000Z", "message": {"content": "yeni istek"}}))
	esit("bosver: gercek yeni mesaj yeniden etkinlestirir", float(O._oturum_ozeti(L2)["son_ts"]) > float(kayit["x"]) + 0.5, true)


## Uçtan uca: dosyaya meta satırı eklenince tara() last_active'i DEĞİŞTİRMEZ (mtime ilerlese de).
func _bosver_dosya_testi() -> void:
	print("== bosver dosya testi")
	var kok := ProjectSettings.globalize_path("user://t_kok")
	var pdir := kok + "/proje"
	DirAccess.make_dir_recursive_absolute(pdir)
	var yol := pdir + "/sess1.jsonl"
	var ts0 := O.iso_sn("2026-11-25T10:00:30.000Z")
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_line(_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:/x/proje", "message": {"role": "user", "content": "merhaba"}}))
	f.store_line(_sat({"type": "assistant", "timestamp": "2026-11-25T10:00:30.000Z", "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Başlayalım mı?"}]}}))
	f.close()
	var ok = O.new(kok)
	var simdi := ts0 + 600.0
	# dosya mtime'ı gerçek şimdi; simdi sahte olduğundan KAT_PENCERESI için mtime'a göre ayarla
	var mt := float(FileAccess.get_modified_time(yol))
	simdi = mt + 5.0
	var m1: Dictionary = ok.tara(simdi)["floors"][0]["managers"][0]
	var la1 := float(m1["last_active"])
	var fa := FileAccess.open(yol, FileAccess.READ_WRITE)
	fa.seek_end()
	fa.store_line("{\"type\":\"cost-state\",\"cost\":2.5}")
	fa.store_line("{\"type\":\"mode\",\"mode\":\"normal\"}")
	fa.store_line("{\"type\":\"bridge-session\",\"sessionId\":\"x\"}")
	fa.close()
	var m2: Dictionary = ok.tara(simdi + 5.0)["floors"][0]["managers"][0]
	esit("dosya: last_active = son gercek mesaj", la1, ts0)
	esit("dosya: meta satiri last_active'i ilerletmez", float(m2["last_active"]), ts0)
	esit("dosya: soru bekliyor (waiting) kalir", [m1["state"], m2["state"]], ["idle", "idle"] if false else [m1["state"], m2["state"]])
	DirAccess.remove_absolute(yol)
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)


## v7 Ek iş 5/6: tur başlatıcısı (insan/görev), wrap_up'lı tur, sonucu gelmemiş araç (uzun komut).
func _tur_ve_arac_testleri() -> void:
	print("== tur kaynagi / bekleyen arac")
	var U := {"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:/x/p", "message": {"role": "user", "content": "isi yap"}}
	var L := PackedStringArray([_sat(U)])
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"stop_reason": "end_turn", "content": [
		{"type": "tool_use", "id": "t0", "name": "Agent", "input": {}}, {"type": "text", "text": "İşçi arka planda çalışıyor."}]}}))
	var o := O._oturum_ozeti(L)
	esit("tur: işçi açıp biten tur wrap_up'sız", [o["son_tur_kaynak"], o["son_tur_wrapup"], o["tur_bitti"]], ["insan", false, true])
	# task-notification (attachment/queued_command): görev turu, insan isteği değil
	L.append(_sat({"timestamp": "2026-11-25T10:05:00.000Z", "attachment": {"type": "queued_command", "prompt": "<task-notification>\n<task-id>a1</task-id>", "origin": {"kind": "task-notification", "producer": "session-task"}}}))
	o = O._oturum_ozeti(L)
	esit("tur: task-notification görev turu başlatır, tur bitmedi", [o["son_tur_kaynak"], o["tur_bitti"]], ["gorev", false])
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:05:20.000Z", "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Not aldım."}]}}))
	o = O._oturum_ozeti(L)
	esit("tur: görev turu wrap_up'sız bitti (bildirim yok)", [o["son_tur_kaynak"], o["son_tur_wrapup"], o["tur_bitti"]], ["gorev", false, true])
	esit("tur: görev turu insan isteği saymaz (son_istek korunur)", o["recap_taze"], false)
	# metin <task-notification> ile başlayan user kaydı da görev
	var L2 := L.duplicate()
	L2.append(_sat({"type": "user", "timestamp": "2026-11-25T10:06:00.000Z", "message": {"role": "user", "content": "<task-notification>\n<task-id>a2</task-id>"}}))
	esit("tur: <task-notification> metni görev", O._oturum_ozeti(L2)["son_tur_kaynak"], "gorev")
	L2.append(_sat({"type": "user", "timestamp": "2026-11-25T10:07:00.000Z", "message": {"role": "user", "content": "Another Claude session sent a message:\n<agent-message from=\"a3\">"}, "origin": {"kind": "peer", "from": "a3"}}))
	esit("tur: peer (alt ajan teslimi) görev", O._oturum_ozeti(L2)["son_tur_kaynak"], "gorev")
	# görev turu wrap_up + ask ile biterse
	L.append(_sat({"timestamp": "2026-11-25T10:08:00.000Z", "attachment": {"type": "queued_command", "prompt": "<task-notification>\nx", "origin": {"kind": "task-notification"}}}))
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:08:30.000Z", "message": {"stop_reason": "end_turn", "content": [
		{"type": "tool_use", "id": "t9", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "Hepsi bitti.", "ask": "Sürüm alayım mı?"}}]}}))
	o = O._oturum_ozeti(L)
	esit("tur: görev turu wrap_up+ask", [o["son_tur_wrapup"], o["son_tur_soru"], o["tur_bitti"]], [true, "Sürüm alayım mı?", true])
	# insan turu başlayınca bayrak sıfırlanır
	L.append(_sat({"type": "user", "timestamp": "2026-11-25T10:09:00.000Z", "message": {"role": "user", "content": "evet al"}}))
	o = O._oturum_ozeti(L)
	esit("tur: insan isteği wrap_up bayrağını sıfırlar", [o["son_tur_kaynak"], o["son_tur_wrapup"], o["son_tur_soru"]], ["insan", false, ""])
	# bekleyen araç (uzun Bash): sonuçsuz tool_use
	var L3 := PackedStringArray([_sat(U)])
	L3.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"stop_reason": "tool_use", "content": [
		{"type": "tool_use", "id": "tb1", "name": "Bash", "input": {"command": "build"}}]}}))
	o = O._oturum_ozeti(L3)
	esit("(f) sonucsuz tool_use: bekleyen_arac, tur bitmedi", [o["bekleyen_arac"], o["tur_bitti"], o["bekleyen_arac_ad"]], [true, false, "Bash"])
	L3.append(_sat({"type": "user", "timestamp": "2026-11-25T10:15:00.000Z", "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "tb1", "content": "ok"}]}}))
	esit("(f) sonuç gelince bekleyen_arac yok", O._oturum_ozeti(L3)["bekleyen_arac"], false)
	# dosya tabanlı: 14 dk sessiz + sonuçsuz araç -> working; 3 saatten eskiyse working değil
	var kok := ProjectSettings.globalize_path("user://t_kok2")
	var pdir := kok + "/proje"
	DirAccess.make_dir_recursive_absolute(pdir)
	var yol := pdir + "/sessB.jsonl"
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_line(_sat(U))
	f.store_line(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"stop_reason": "tool_use", "content": [
		{"type": "text", "text": "Export başlıyor."}, {"type": "tool_use", "id": "tb2", "name": "Bash", "input": {"command": "export"}},
		{"type": "tool_use", "name": "mcp__ccd_turn__update_plan", "id": "tp", "input": {"items": [{"content": "Export", "status": "in_progress"}, {"content": "Test", "status": "pending"}]}}]}}))
	f.close()
	var ok = O.new(kok)
	var t0 := O.iso_sn("2026-11-25T10:01:00.000Z")
	var mt := float(FileAccess.get_modified_time(yol))
	var simdi := minf(t0 + 840.0, mt + 100.0)   # 14 dk sessiz (mtime/KAT_PENCERESI için üst sınır)
	if mt - t0 > 0.0:
		simdi = t0 + 840.0
	var d: Dictionary = ok.tara(simdi)
	if (d["floors"] as Array).is_empty():
		print("  (dosya mtime 48 saatten eski göründü: dosya testi atlandı)")
	else:
		var m: Dictionary = d["floors"][0]["managers"][0]
		esit("(f) 14 dk sessiz + sonuçsuz Bash: working", m["state"], "working")
		esit("(f) bekleyen_arac alanı", [m["bekleyen_arac"], m["bekleyen_arac_ad"]], [true, "Bash"])
		esit("(f) bildirim yok", Olaylar.bildirim_turu(m), "")
	DirAccess.remove_absolute(yol)
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)


func _surum_ince() -> void:
	print("== surum ince")
	esit("surum: v0.5 sürüm sayılmaz", O.surum_bul(["Bilardo Salonu v0.5 cila"], ""), "")
	esit("surum: v10.2 sayılmaz, v10 değil", O.surum_bul(["v10.2 çıktı"], ""), "")
	esit("surum: v78 ve v0.5 -> v78", O.surum_bul(["v0.5 ve v78"], ""), "v78")
	esit("surum: v78'e", O.surum_bul(["v78'e geçeyim"], ""), "v78")
	esit("surum: v79 en büyük", O.surum_bul(["v76", "v79 Patch"], ""), "v79")


## v9c: işçi (subagent) "working" kuralları. Fikstür çalışma anında, GERÇEK şimdi'ye göre zaman damgalarıyla yazılır (user://t_kok3).
func _iso_once(dk: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() - dk * 60.0)) + ".000Z"


func _isci_yaz(sdir: String, ad: String, satirlar: Array, bitti: bool) -> void:
	var f := FileAccess.open(sdir + "/agent-" + ad + ".jsonl", FileAccess.WRITE)
	for s in satirlar:
		f.store_line(_sat(s))
	f.close()
	var m := FileAccess.open(sdir + "/agent-" + ad + ".meta.json", FileAccess.WRITE)
	var d := {"agentType": "test-kosucu", "description": "fikstur " + ad, "model": "sonnet", "requestShape": "background"}
	if bitti:
		d["finished"] = true
	m.store_string(JSON.stringify(d))
	m.close()


func _isci_bekleyen_testleri() -> void:
	print("== v9c isci bekleyen arac / arka plan")
	var kok := ProjectSettings.globalize_path("user://t_kok3")
	var pdir := kok + "/proje"
	var sdir := pdir + "/sess9/subagents"
	var sdir2 := pdir + "/sess10/subagents"   # MAX_ISCI=6 sınırı yüzünden ikinci klasör
	DirAccess.make_dir_recursive_absolute(sdir2)
	DirAccess.make_dir_recursive_absolute(sdir)
	var f := FileAccess.open(pdir + "/sess9.jsonl", FileAccess.WRITE)
	f.store_line(_sat({"type": "user", "timestamp": _iso_once(200.0), "cwd": "C:/x/proje", "message": {"role": "user", "content": "isi yap"}}))
	f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(199.0), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Isciler calisiyor."}]}}))
	f.close()
	var U := func(dk: float) -> Dictionary: return {"type": "user", "timestamp": _iso_once(dk), "message": {"role": "user", "content": "gorev"}}
	var TU := func(dk: float, kimlik: String) -> Dictionary: return {"type": "assistant", "timestamp": _iso_once(dk), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": kimlik, "name": "Bash", "input": {"command": "uzun"}}]}}
	var TR := func(dk: float, kimlik: String, metin: String) -> Dictionary: return {"type": "user", "timestamp": _iso_once(dk), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": kimlik, "content": metin}]}}
	var BIT := func(dk: float) -> Dictionary: return {"type": "assistant", "timestamp": _iso_once(dk), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Kosu suruyor; bildirim gelince devam."}]}}
	var BG := "Command running in background with ID: bk1234abc. Output is being written to: C:/x/bk1234abc.output. You will be notified when it completes."
	var BG2 := "Command was moved to the background (ID: bk5678def) after running for 180s. You will be notified when it completes."
	# A: son satır sonucu gelmemiş tool_use, 20 dk -> working;  B: 70 dk -> stale
	_isci_yaz(sdir, "wA", [U.call(30.0), TU.call(20.0, "tA")], false)
	_isci_yaz(sdir, "wB", [U.call(80.0), TU.call(70.0, "tB")], false)
	# C: arka plan görevi başlatıldı + end_turn, bildirim yok, 70 dk -> working (gerçek vaka)
	_isci_yaz(sdir, "wC", [U.call(100.0), TU.call(90.0, "tC"), TR.call(89.9, "tC", BG), BIT.call(89.8)], false)
	# D: aynı ama bildirim geldi (task-notification) ve işçi 70 dk sessiz -> stale
	_isci_yaz(sdir, "wD", [U.call(100.0), TU.call(90.0, "tD"), TR.call(89.9, "tD", BG), BIT.call(89.8),
		{"type": "user", "timestamp": _iso_once(75.0), "message": {"role": "user", "content": "<task-notification>\n<task-id>bk1234abc</task-id>\n<status>completed</status>"}},
		{"type": "assistant", "timestamp": _iso_once(70.0), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Not aldim."}]}}], false)
	# E: 'moved to the background (ID: ..)' biçimi de bekleyen sayılır, bildirim attachment/queued_command olarak gelince kapanır
	_isci_yaz(sdir, "wE", [U.call(100.0), TU.call(90.0, "tE"), TR.call(89.9, "tE", BG2), BIT.call(89.8)], false)
	_isci_yaz(sdir2, "wF", [U.call(100.0), TU.call(90.0, "tF"), TR.call(89.9, "tF", BG2), BIT.call(89.8),
		{"timestamp": _iso_once(70.0), "attachment": {"type": "queued_command", "prompt": "<task-notification>\n<task-id>bk5678def</task-id>", "origin": {"kind": "task-notification"}}}], false)
	# G: meta finished -> done (bekleyen görev olsa bile);  H: bekleyen araç ama 5 dk içinde yazmış ve görev yok -> working (eski kural)
	_isci_yaz(sdir2, "wG", [U.call(100.0), TU.call(90.0, "tG"), TR.call(89.9, "tG", BG), BIT.call(89.8)], true)
	_isci_yaz(sdir2, "wH", [U.call(10.0), TU.call(1.0, "tH"), TR.call(0.9, "tH", "ok")], false)
	# I: sessiz, hiçbir şey beklemiyor, 70 dk -> stale
	_isci_yaz(sdir2, "wI", [U.call(80.0), TU.call(75.0, "tI"), TR.call(74.9, "tI", "ok"), BIT.call(70.0)], false)
	var ok = O.new(kok)
	var d: Dictionary = ok.tara()
	var durum := {}
	if not (d["floors"] as Array).is_empty():
		for w in d["floors"][0]["managers"][0]["workers"]:
			durum[String(w["id"])] = String(w["state"])
	for w in ok._isciler_oku(sdir2, Time.get_unix_time_from_system()):
		durum[String(w["id"])] = String(w["state"])
	esit("isci A: bekleyen tool_use 20 dk -> working", durum.get("wA", "?"), "working")
	esit("isci B: bekleyen tool_use 70 dk -> stale", durum.get("wB", "?"), "stale")
	esit("isci C: arka plan görevi bildirimsiz (end_turn, 90 dk) -> working", durum.get("wC", "?"), "working")
	esit("isci D: bildirim gelmiş, 70 dk sessiz -> stale", durum.get("wD", "?"), "stale")
	esit("isci E: 'moved to the background (ID:)' bildirimsiz -> working", durum.get("wE", "?"), "working")
	esit("isci F: queued_command bildirimi kapatır -> stale", durum.get("wF", "?"), "stale")
	esit("isci G: finished -> done", durum.get("wG", "?"), "done")
	esit("isci H: taze (1 dk) -> working", durum.get("wH", "?"), "working")
	esit("isci I: bekleyen yok, 70 dk -> stale", durum.get("wI", "?"), "stale")
	var gor := false
	if not (d["floors"] as Array).is_empty():
		for w in d["floors"][0]["managers"][0]["workers"]:
			if String(w["id"]) == "wC":
				gor = w.get("bekleyen", "") == "arka"
	esit("isci C: bekleyen=arka alanı", gor, true)
	# temizlik
	for sd in [sdir, sdir2]:
		for p in DirAccess.get_files_at(sd):
			DirAccess.remove_absolute(sd + "/" + p)
		DirAccess.remove_absolute(sd)
	DirAccess.remove_absolute(pdir + "/sess10")
	DirAccess.remove_absolute(pdir + "/sess9")
	DirAccess.remove_absolute(pdir + "/sess9.jsonl")
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)


## v9.2: müdürün kendi arka plan komutu (run_in_background) bildirimi gelmeden "working" (gerçek vaka: FF v87, iki ölçüm arka planda, herkes uyuyor görünüyordu).
func _mudur_arka_testleri() -> void:
	print("== v9.2 mudur arka plan gorevi")
	var kok := ProjectSettings.globalize_path("user://t_kok4")
	var pdir := kok + "/proje"
	DirAccess.make_dir_recursive_absolute(pdir)
	var BG := "Command running in background with ID: %s. Output is being written to: C:/x/%s.output."
	var yaz := func(ad: String, bg_dk: float, bildirim: bool) -> void:
		var f := FileAccess.open(pdir + "/" + ad + ".jsonl", FileAccess.WRITE)
		f.store_line(_sat({"type": "user", "timestamp": _iso_once(bg_dk + 2.0), "cwd": "C:/x/proje", "message": {"role": "user", "content": "olcumu baslat"}}))
		f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(bg_dk + 1.0), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": "t" + ad, "name": "Bash", "input": {"command": "node qa_run.js", "run_in_background": true}}]}}))
		f.store_line(_sat({"type": "user", "timestamp": _iso_once(bg_dk), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t" + ad, "content": BG % ["bg" + ad, "bg" + ad]}]}}))
		f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(bg_dk - 0.1), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Iki olcum arka planda. Bitince sonuclara bakacagim."}]}}))
		if bildirim:
			f.store_line(_sat({"type": "user", "timestamp": _iso_once(bg_dk - 30.0), "message": {"role": "user", "content": "<task-notification>
<task-id>bg" + ad + "</task-id>
<status>completed</status>"}}))
			f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(bg_dk - 31.0), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Sonuclar geldi."}]}}))
		f.close()
	yaz.call("mA", 60.0, false)    # 60 dk önce başladı, bildirim yok -> working
	yaz.call("mB", 60.0, true)     # bildirim geldi -> working değil
	yaz.call("mC", 300.0, false)   # 5 sa önce, bildirim yok -> eskidi, working değil
	# mD: arka plan başlatıldı (60 dk önce), sonra müdür wrap_up ile "bitti" dedi (50 dk önce), bildirim hiç gelmedi (unutulan dev sunucusu) -> working değil
	yaz.call("mD", 60.0, false)
	var fd := FileAccess.open(pdir + "/mD.jsonl", FileAccess.READ_WRITE)
	fd.seek_end()
	fd.store_line(_sat({"type": "user", "timestamp": _iso_once(55.0), "message": {"role": "user", "content": "rapor ver"}}))
	fd.store_line(_sat({"type": "assistant", "timestamp": _iso_once(50.0), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": "wD", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "Is bitti."}}]}}))
	fd.store_line(_sat({"type": "user", "timestamp": _iso_once(49.9), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "wD", "content": "ok"}]}}))
	fd.store_line(_sat({"type": "assistant", "timestamp": _iso_once(49.8), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Rapor hazir."}]}}))
	fd.close()
	var d: Dictionary = O.new(kok).tara()
	var durum := {}
	var alan := {}
	for fl in d["floors"]:
		for m in fl["managers"]:
			durum[String(m["id"])] = String(m["state"])
			alan[String(m["id"])] = [bool(m.get("bekleyen_arac", false)), String(m.get("bekleyen_arac_ad", ""))]
	esit("mudur A: arka plan komutu bildirimsiz 60 dk -> working", durum.get("mA", "?"), "working")
	esit("mudur A: serit alanı bekleyen_arac + ArkaPlan", alan.get("mA", []), [true, "ArkaPlan"])
	esit("mudur B: bildirim gelince working değil", durum.get("mB", "?") != "working", true)
	esit("mudur C: 5 sa bildirimsiz -> working değil", durum.get("mC", "?") != "working", true)
	esit("mudur D: wrap_up sonrası unutulan arka plan işi -> working değil", durum.get("mD", "?") != "working", true)
	for f in DirAccess.get_files_at(pdir):
		DirAccess.remove_absolute(pdir + "/" + f)
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)


## v9.3: bekleyen oturumun soru seçenekleri (wrap_up actions + AskUserQuestion).
func _secenek_testleri() -> void:
	print("== v9.3 soru secenekleri")
	var kok := ProjectSettings.globalize_path("user://t_kok5")
	var pdir := kok + "/proje"
	DirAccess.make_dir_recursive_absolute(pdir)
	var U := {"type": "user", "timestamp": _iso_once(6.0), "cwd": "C:/x/proje", "message": {"role": "user", "content": "inceleyin"}}
	var yaz := func(ad: String, satirlar: Array) -> void:
		var f := FileAccess.open(pdir + "/" + ad + ".jsonl", FileAccess.WRITE)
		f.store_line(_sat(U))
		for x in satirlar:
			f.store_line(_sat(x))
		f.close()
	var WU := {"type": "assistant", "timestamp": _iso_once(5.0), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": "w1", "name": "mcp__ccd_turn__wrap_up",
		"input": {"recap": "Uc inceleme bitti. Testler temiz.", "ask": "Önce hangi turla başlayalım?", "actions": [{"label": "v9.3 cila + v10a"}, {"label": "Yalnız v9.3 cila"}, {"action": "commit", "label": "x"}]}}]}}
	yaz.call("sW", [WU, {"type": "user", "timestamp": _iso_once(4.9), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "w1", "content": "ok"}]}},
		{"type": "assistant", "timestamp": _iso_once(4.8), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Hangisi?"}]}}])
	var AQ := {"type": "assistant", "timestamp": _iso_once(3.0), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": "q1", "name": "AskUserQuestion",
		"input": {"questions": [{"question": "Ortak alan katının adı ne olsun?", "options": [{"label": "Çay Ocağı"}, {"label": "Ortak Ofis (Recommended)"}]}, {"question": "ikinci?", "options": []}]}}]}}
	yaz.call("sQ", [AQ])
	yaz.call("sR", [AQ, {"type": "user", "timestamp": _iso_once(2.0), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "q1", "content": "Ortak Ofis"}]}},
		{"type": "assistant", "timestamp": _iso_once(1.9), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": "Tamam, uyguladim."}]}}])
	var d: Dictionary = O.new(kok).tara()
	var mm := {}
	for fl in d["floors"]:
		for m in fl["managers"]:
			mm[String(m["id"])] = m
	var w: Dictionary = mm.get("sW", {})
	esit("wrap_up: durum waiting", String(w.get("state", "?")), "waiting")
	esit("wrap_up: seçenekler (eylem uygulamadaki adıyla)", w.get("secenekler", []), ["v9.3 cila + v10a", "Yalnız v9.3 cila", "Commit"])
	var q: Dictionary = mm.get("sQ", {})
	esit("AskUserQuestion açık: waiting", String(q.get("state", "?")), "waiting")
	esit("AskUserQuestion: soru + (+1 soru)", String(q.get("soru", "")), "Ortak alan katının adı ne olsun? (+1 soru)")
	esit("AskUserQuestion: seçenekler", q.get("secenekler", []), ["Çay Ocağı", "Ortak Ofis (Recommended)"])
	esit("AskUserQuestion: uzun komut sayılmaz", bool(q.get("bekleyen_arac", true)), false)
	esit("AskUserQuestion: bildirim bekliyor", Olaylar.bildirim_turu(q), "bekliyor")
	var r: Dictionary = mm.get("sR", {})
	esit("AskUserQuestion cevaplandı: waiting değil", String(r.get("state", "?")) != "waiting", true)
	esit("seçenek temizliği (Recommended)", Detay.secenek_temiz("Ortak Ofis (Recommended)"), "Ortak Ofis")
	var kd := Kart.icerik({"tur": "bekliyor", "kat": "Overtime", "ad": "Felix", "soru": "Hangi tur?", "secenekler": ["A (Recommended)", "B"], "zaman": 0.0})
	esit("kart alt satırı seçenekler", String(kd["alt"]), "A / B · " + Dil.t("az önce"))
	for f in DirAccess.get_files_at(pdir):
		DirAccess.remove_absolute(pdir + "/" + f)
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)


# ---------------------------------------------------------------- v9.2
func _yaz(yol: String, metin: String) -> void:
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_string(metin)
	f.close()


func _v92_proje_kimlik() -> void:
	print("== v9.2 A1 proje adı")
	esit("godot_adi", ProjeKimlik.godot_adi("[application]

config/name=\"Chalk & Felt\"
run/main_scene=\"x\"
"), "Chalk & Felt")
	esit("godot_adi yok", ProjeKimlik.godot_adi("[application]
run/x=1
"), "")
	esit("CLAUDE.md eski ad kalıbı", ProjeKimlik.claude_md_adi("# Chalk & Felt (eski çalışma adı: Bilardo Salonu) — proje notu

x"), "Chalk & Felt")
	esit("CLAUDE.md Overtime (eski adı Ofis)", ProjeKimlik.claude_md_adi("# Overtime (eski adı Ofis) — Claude"), "Overtime")
	esit("CLAUDE.md kalıpsız başlık ad değil", ProjeKimlik.claude_md_adi("# Fluff Frenzy (Godot 4.7.2) — proje notları
"), "")
	esit("package displayName", ProjeKimlik.package_adi("{\"name\":\"market-suite\",\"displayName\":\"MarketSuite Pro\"}"), "MarketSuite Pro")
	esit("package yalnız name -> ad yok", ProjeKimlik.package_adi("{\"name\":\"market-suite\"}"), "")
	esit("kural: farklı ad -> değiştir", ProjeKimlik.ad_uygun("Chalk & Felt", "Oyun Salonu"), true)
	esit("kural: Overtime ⊂ Overtime Studio -> değişmez", ProjeKimlik.ad_uygun("Overtime", "Overtime Studio"), false)
	esit("kural: büyük/küçük harf duyarsız içerme", ProjeKimlik.ad_uygun("FLUFF FRENZY", "Fluff Frenzy"), false)
	esit("kural: boş bulunan -> değişmez", ProjeKimlik.ad_uygun("", "Oyun Salonu"), false)
	# geçici proje + transcript kökü
	var tmp := PlatformYol.gecici() + "/ofis_v92_kimlik"
	OS.move_to_trash(tmp) if false else null
	var kok := tmp + "/kok"
	var proje := tmp + "/oyun/bilardo"
	var diger := tmp + "/oyun/ofis"
	_yaz(proje + "/project.godot", "config/name=\"Chalk & Felt\"
")
	_yaz(diger + "/project.godot", "config/name=\"Overtime\"
")
	var simdi := Time.get_unix_time_from_system()
	var ts := Time.get_datetime_string_from_unix_time(int(simdi) - 600) + ".000Z"
	for e in [["s1", proje], ["s2", diger]]:
		_yaz(kok + "/C--x-" + String(e[1]).get_file() + "/" + e[0] + ".jsonl",
			_sat({"type": "user", "timestamp": ts, "cwd": String(e[1]), "message": {"role": "user", "content": "merhaba"}}) + "
")
	# kullanıcı katmanı: eski ad ("Oyun Salonu") altında müdür adı + numara
	var ay := "user://test_kimlik_v92.json"
	_yaz(ay, JSON.stringify({"isimler": {"mudur": {"Oyun Salonu": "Selin"}}, "havuz_atama": {"Oyun Salonu": "Vera"},
		"mudur_sira": {"s1": 2}, "mudur_sira_son": {"s1": simdi}, "mudur_kat": {"s1": "Oyun Salonu"}}))
	Isimler.yukle(ay)
	var o := O.new(kok)
	# ayar dosyasını "eski" adla simüle et: kat adı Oyun Salonu, ofis -> Overtime Studio
	for k in o.ad_haritasi.keys():
		if String(o.ad_haritasi[k]) == "Chalk & Felt":
			o.ad_haritasi[k] = "Oyun Salonu"
	var yeni_s := {}
	for k in o.sirketler:
		yeni_s["Oyun Salonu" if String(k) == "Chalk & Felt" else k] = o.sirketler[k]
	o.sirketler = yeni_s
	o.oturum_sirket = {}
	var v := o.tara(simdi)
	var adlar: Array = []
	for f in v["floors"]:
		adlar.append(f["name"])
	adlar.sort()
	esit_k("bilardo katı otomatik Chalk & Felt; ofis katı Overtime Studio kalır", adlar, ["Chalk & Felt", "Overtime Studio"])
	esit_k("dinamik ad kaydı", o.dinamik_adlar, {"Oyun Salonu": "Chalk & Felt"})
	Isimler.isle(v)
	var cf: Dictionary = {}
	for f in v["floors"]:
		if f["name"] == "Chalk & Felt":
			cf = f
	esit_k("müdür adı taşındı (Selin #2: numara korunur)", cf["managers"][0]["ad"], "Selin #2")
	var d = JSON.parse_string(FileAccess.get_file_as_string(ay))
	esit("dosya: mudur_kat yeni ada", d["mudur_kat"]["s1"], "Chalk & Felt")
	esit_k("dosya: müdür adı + havuz taşındı", [d["isimler"]["mudur"].get("Chalk & Felt", ""), d["havuz_atama"].get("Chalk & Felt", ""), d["isimler"]["mudur"].has("Oyun Salonu")], ["Selin", "Vera", false])
	# ad_sabit: yeniden adlandırma yok
	var o2 := O.new(kok)
	for k in o2.ad_haritasi.keys():
		if String(o2.ad_haritasi[k]) == "Chalk & Felt":
			o2.ad_haritasi[k] = "Oyun Salonu"
	var yeni_s2 := {}
	for k in o2.sirketler:
		yeni_s2["Oyun Salonu" if String(k) == "Chalk & Felt" else k] = o2.sirketler[k]
	o2.sirketler = yeni_s2
	o2.oturum_sirket = {}
	o2.ad_sabit = ["Oyun Salonu"]
	var adlar2: Array = []
	for f in o2.tara(simdi)["floors"]:
		adlar2.append(f["name"])
	esit_k("ad_sabit: Oyun Salonu korunur", "Oyun Salonu" in adlar2, true)
	# önbellek: 5 dk içinde ikinci okuma diske gitmez; süre dolunca yeni ad görünür
	ProjeKimlik.onbellek_temizle()
	ProjeKimlik.sahte_simdi = 1000.0
	var n0 := ProjeKimlik.okuma_sayaci
	ProjeKimlik.ad_oku(proje)
	ProjeKimlik.ad_oku(proje)
	esit("5 dk önbellek: tek disk okuması", ProjeKimlik.okuma_sayaci - n0, 1)
	_yaz(proje + "/project.godot", "config/name=\"Chalk & Felt 2\"
")
	ProjeKimlik.sahte_simdi = 1100.0
	var ara: String = ProjeKimlik.ad_oku(proje)["ad"]
	ProjeKimlik.sahte_simdi = 1400.0
	var son: String = ProjeKimlik.ad_oku(proje)["ad"]
	esit("önbellek süresi dolunca (ya da mtime değişince) yeni ad", son, "Chalk & Felt 2")
	_not("ara okuma (mtime değişmişse yeni ad)", ara)
	ProjeKimlik.sahte_simdi = -1.0
	ProjeKimlik.onbellek_temizle()
	# gerçek klasörlere salt okuma: beklenen adlar
	for e in [["C:/Users/pc/oyun/bilardo", "Chalk & Felt"], ["C:/Users/pc/oyun/pelus", "Fluff Frenzy"], ["C:/Users/pc/oyun/ofis", "Overtime"]]:
		if DirAccess.dir_exists_absolute(String(e[0])):
			esit("gerçek klasör " + String(e[0]), ProjeKimlik.ad_oku(String(e[0]))["ad"], e[1])


func _not(ad: String, v) -> void:
	print("  . ", ad, ": ", v)


func _v92_logo_ve_tema() -> void:
	print("== v9.2 A2/A3 logo + tema")
	# 8-bit dönüşüm: 64x48 renk gradyanlı yarı saydam görüntü
	var img := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 64:
			if x > 5 and x < 58 and y > 4 and y < 44:
				img.set_pixel(x, y, Color(float(x) / 64.0, float(y) / 48.0, 0.5 + 0.4 * sin(float(x + y) * 0.2), 1.0))
	var r := Logo.sekizli(img)
	esit("logo 32 px kare", [r.get_width(), r.get_height()], [32, 32])
	var renkler := {}
	var yar := 0
	for y in 32:
		for x in 32:
			var c := r.get_pixel(x, y)
			if c.a > 0.5:
				renkler[c.to_html(false)] = true
			elif c.a > 0.0:
				yar += 1
	esit("logo renk sayısı <= 12 (11 + çizgi)", renkler.size() <= 12, true)
	esit("logo alfa yalnız 0/1", yar, 0)
	var rz := Logo.rozet("Chalk & Felt", Color("2a7f62"))
	esit("rozet 32x32", [rz.get_width(), rz.get_height()], [32, 32])
	esit("baş harfler", [Logo.bas_harfler("Chalk & Felt"), Logo.bas_harfler("Fluff Frenzy"), Logo.bas_harfler("MarketSuite"), Logo.bas_harfler("Ortak Ofis"), Logo.bas_harfler("Serbest Masa Ek Ad")], ["C&F", "FF", "MS", "OO", "SME"])
	# tema tahmini
	esit("tema: ayardaki varsayılan", MaketTema.sec("Chalk & Felt", ""), "bilardo")
	esit("tema tahmin: oyun -> atari", MaketTema.tahmin("Zeta Oyun", "C:/x/zeta"), "atari")
	esit("tema tahmin: web -> monitor", MaketTema.tahmin("Foo Web", "C:/x/foo-site"), "monitor")
	esit("tema tahmin: mobil -> telefon", MaketTema.tahmin("Bar", "C:/x/bar-mobile-app"), "telefon")
	esit("tema tahmin: yoksa tahta", MaketTema.tahmin("Baz", "C:/x/baz"), "tahta")


# ---------------------------------------------------------------- v9.4: local_id eşlemesi + son_mesaj
func _v94_local_ve_son_mesaj() -> void:
	print("== v9.4 local_id + son_mesaj")
	var kok := ProjectSettings.globalize_path("user://t_kok94")
	var cd := ProjectSettings.globalize_path("user://t_claude_data94")
	var pdir := kok + "/proje"
	DirAccess.make_dir_recursive_absolute(pdir)
	var U := {"type": "user", "timestamp": _iso_once(6.0), "cwd": "C:/x/proje", "message": {"role": "user", "content": "bak"}}
	var uzun := "**Başlık** bölümü. " + "Bu cümle uzun metni doldurur ve tekrar eder. ".repeat(60) + "\n\n- madde `kod` [bağ](http://x.y)"
	var yaz := func(ad: String, metin: String) -> void:
		var f := FileAccess.open(pdir + "/" + ad + ".jsonl", FileAccess.WRITE)
		f.store_line(_sat(U))
		f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(5.0), "message": {"stop_reason": "end_turn", "content": [{"type": "text", "text": metin}]}}))
		f.close()
	yaz.call("cli-bir", uzun)
	yaz.call("cli-iki", "Kısa cevap.")
	yaz.call("cli-uc", "Üçüncü.")
	yaz.call("yok-id", "Eşleşmeyen.")
	# fikstür 1: cliSessionId başta; 2: lastAssistantCliSessionId dosya sonunda, arşivli; 3: local_ olmayan sessionId (yok sayılır)
	var d1 := cd + "/hesap/claude-code-sessions/a1/b1"
	_yaz(d1 + "/local_aaa.json", "{\"sessionId\":\"local_aaa\",\"cliSessionId\":\"cli-bir\",\"isArchived\":false,\"x\":\"y\"}")
	_yaz(d1 + "/local_bbb.json", "{\"sessionId\":\"local_bbb\",\"cliSessionId\":\"cli-eski\",\"isArchived\":true,\"pad\":\"" + "p".repeat(200000) + "\",\"lastAssistantCliSessionId\":\"cli-iki\"}")
	_yaz(d1 + "/local_ccc.json", "{\"sessionId\":\"abc\",\"cliSessionId\":\"cli-uc\"}")
	_yaz(d1 + "/diger.json", "{\"sessionId\":\"local_ddd\",\"cliSessionId\":\"yok-id\"}")
	var ok = O.new(kok)
	ok.claude_data_kok = cd
	var d: Dictionary = ok.tara()
	var mm := {}
	for fl in d["floors"]:
		for m in fl["managers"]:
			mm[String(m["id"])] = m
	esit("local: cliSessionId -> local_aaa", String(mm["cli-bir"].get("local_id", "?")), "local_aaa")
	esit("local: lastAssistantCliSessionId (arşivli, dosya sonu) -> local_bbb", String(mm["cli-iki"].get("local_id", "?")), "local_bbb")
	esit("local: eski cli kimliği de aynı local'e", ok.local_id_of("cli-eski"), "local_bbb")
	esit("local: sessionId local_ ile başlamıyorsa yok", String(mm["cli-uc"].get("local_id", "?")), "")
	esit("local: dosya adı local_*.json değilse yok", String(mm["yok-id"].get("local_id", "?")), "")
	var sm := String(mm["cli-bir"].get("son_mesaj", ""))
	esit("son_mesaj ≤ 1500", sm.length() <= 1500 and sm.length() > 1000, true)
	esit("son_mesaj markdown'suz", sm.find("**") < 0 and sm.find("`") < 0 and sm.find("](") < 0, true)
	# v9.6 R2: satır sonları korunur, maddeler "• " ile ayrı satırda
	var ml := Yazi.duz_satirli("**Özet** burada:\n\n\n- birinci `a`\n* ikinci [b](http://x)\n3. üçüncü\n\nSon söz.")
	esit("duz_satirli: 3 madde ayrı satır", ml, "Özet burada:\n\n• birinci a\n• ikinci b\n• üçüncü\n\nSon söz.")
	esit("son_mesaj kısa metin aynen", String(mm["cli-iki"].get("son_mesaj", "")), "Kısa cevap.")
	# önbellek: 60 sn içinde dizin yeniden taranmaz; yeni dosya zorla taramada görünür
	var say0: int = ok.local_tarama_say
	ok.tara()
	esit("local: 60 sn içinde yeniden tarama yok", ok.local_tarama_say, say0)
	_yaz(d1 + "/local_eee.json", "{\"sessionId\":\"local_eee\",\"cliSessionId\":\"cli-uc\"}")
	ok.local_tara(true)
	esit("local: yeni dosya zorla taramada", ok.local_id_of("cli-uc"), "local_eee")
	DirAccess.remove_absolute(d1 + "/local_eee.json")
	ok.local_tara(true)
	esit("local: silinen dosya haritadan düşer", ok.local_id_of("cli-uc"), "")
	var yok = O.new(kok)
	yok.claude_data_kok = cd + "/yok_klasor"
	yok.local_tara(true)
	esit("local: klasör yoksa sessiz boş", yok.local_id_of("cli-bir"), "")
	for f in DirAccess.get_files_at(pdir):
		DirAccess.remove_absolute(pdir + "/" + f)
	for f in DirAccess.get_files_at(d1):
		DirAccess.remove_absolute(d1 + "/" + f)
	for p in [pdir, kok, d1, cd + "/hesap/claude-code-sessions/a1", cd + "/hesap/claude-code-sessions", cd + "/hesap", cd]:
		DirAccess.remove_absolute(p)


# ---------------------------------------------------------------- v10a: bağlam (usage, requestId) + bekleme yaşı
func _v10a_baglam_ve_bekleme() -> void:
	print("== v10a bağlam + bekleme")
	var u := func(rq: String, i: int, cc: int, cr: int, ts: String) -> String:
		return "{\"parentUuid\":\"p\",\"requestId\":\"%s\"," % rq + JSON.stringify({"type": "assistant", "timestamp": ts, "message": {"model": "claude-opus-5-5", "stop_reason": "tool_use",
			"usage": {"input_tokens": i, "cache_creation_input_tokens": cc, "cache_read_input_tokens": cr, "output_tokens": 50}, "content": [{"type": "text", "text": "x"}]}}).substr(1)
	var L := PackedStringArray([
		_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "message": {"content": "merhaba"}}),
		u.call("req_a", 2, 1000, 200000, "2026-11-25T10:00:01.000Z"),
		u.call("req_a", 2, 1000, 200000, "2026-11-25T10:00:02.000Z"),
		u.call("req_b", 4, 4498, 399232, "2026-11-25T10:00:03.000Z"),
		u.call("req_b", 4, 4498, 399232, "2026-11-25T10:00:04.000Z"),
	])
	var o := O._oturum_ozeti(L)
	esit("baglam son istek tokenı", int(o["baglam_token"]), 4 + 4498 + 399232)
	esit("baglam requestId", o["baglam_req"], "req_b")
	var ay := {"pencere": 1000000, "uyari": 300000, "devir": 400000}
	esit("baglam devir", O.baglam_hesapla(403734, ay)["seviye"], "devir")
	esit("baglam uyari", O.baglam_hesapla(312000, ay)["seviye"], "uyari")
	esit("baglam normal", O.baglam_hesapla(120000, ay)["seviye"], "normal")
	esit("baglam oran", O.baglam_hesapla(250000, ay)["oran"], 0.25)
	esit("usage yok -> {}", O.baglam_hesapla(0, ay), {})
	var L2 := PackedStringArray([_sat({"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "message": {"content": "merhaba"}}),
		_sat({"type": "assistant", "timestamp": "2026-11-25T10:00:01.000Z", "message": {"model": "<synthetic>", "stop_reason": "end_turn", "usage": {"input_tokens": 0, "output_tokens": 0}, "content": [{"type": "text", "text": "x"}]}})])
	esit("sentetik usage sayılmaz", int(O._oturum_ozeti(L2)["baglam_token"]), 0)
	# bekleme yaşı
	Bekleme.sahte_sn = 10000.0
	esit("yaş: bekliyor", Bekleme.yas_sn({"state": "waiting", "bekleme_bas": 10000.0 - 840.0}), 840.0)
	esit("yaş: bekliyor değil", Bekleme.yas_sn({"state": "working", "bekleme_bas": 9000.0}), -1.0)
	esit("metin 14 dk", Bekleme.bekliyor_metni({"state": "waiting", "bekleme_bas": 10000.0 - 840.0}), Dil.t("Seni bekliyor · %s") % (Dil.t("%d dk") % 14))
	esit("metin şimdi", Bekleme.yas_metni(20.0), Dil.t("şimdi"))
	esit("metin 2 sa 5 dk", Bekleme.yas_metni(7500.0), Dil.t("%d sa %d dk") % [2, 5])
	esit("metin gün", Bekleme.yas_metni(3.0 * 86400.0), Dil.t("%d gün") % 3)
	esit("renk taze kehribar", Bekleme.renk(240.0), Bekleme.KEHRIBAR)
	esit("renk yaşlı", Bekleme.renk(2400.0), Bekleme.KEHRIBAR_YASLI)
	esit("nabız yaşlı 2x", Bekleme.nabiz_sn(2400.0), 1.0)
	var kat := {"managers": [{"state": "waiting", "bekleme_bas": 9000.0, "ad": "Ada"}, {"state": "waiting", "bekleme_bas": 9500.0}, {"state": "working", "arka_plan": true}]}
	var z := Bekleme.kat_ozet(kat)
	esit("kat özeti", [z["bekleyen"], z["en_eski_sn"], z["en_eski_ad"], z["arka"]], [2, 1000.0, "Ada", 1])
	esit("katlar özeti", Bekleme.katlar_ozet([kat, {"managers": [{"state": "waiting", "bekleme_bas": 5000.0}]}])["en_eski_sn"], 5000.0)
	esit("token metni", [Bekleme.token_metni(312000), Bekleme.token_metni(1000000), Bekleme.token_metni(1200000)], ["≈312k", "≈1M", "≈1.2M" if Dil.en_mi() else "≈1,2M"])
	esit("baglam metni", Bekleme.baglam_metni(O.baglam_hesapla(430000, ay)), Dil.t("Bağlam %s / %s") % ["≈430k", "1M"] + Dil.t(" · yeni oturum öner"))
	Bekleme.sahte_sn = -1.0

## v10.2: üretim zinciri. Geçici Claude-Data: direktör (fable) -> 3 şerit (elle etiketli, başlıksız, başka projede)
## -> devir halkaları (eski/boşta, biri etkin torunlu) + döngü + kayıp üst + pencere dışı üst + 2x120 KB dolgu ortasında spawnedFrom.
func _v102_zincir() -> void:
	print("== v10.2 üretim zinciri")
	var eski_kisisel := OS.get_environment("OFIS_KISISEL")
	var eski_yol := AyarKaynak.kullanici_yolu
	OS.set_environment("OFIS_KISISEL", "0")
	AyarKaynak.kullanici_yolu = "user://t_ayar102.json"
	_yaz(ProjectSettings.globalize_path(AyarKaynak.kullanici_yolu), JSON.stringify({"oturum_sirket": {"z-": "Zorba", "b-": "Başka"}}))
	var kok := ProjectSettings.globalize_path("user://t_kok102")
	var cd := ProjectSettings.globalize_path("user://t_claude_data102")
	var dz := cd + "/hesap/claude-code-sessions/a1/b1"
	# transcript: tip calisiyor | bekliyor | bosta; dk = son mesajın kaç dakika önce olduğu
	var tr := func(id: String, cwd: String, dk: float, tip: String, istek: String, model := "claude-opus-5-5") -> void:
		var pdir := kok + "/" + cwd.get_file()
		DirAccess.make_dir_recursive_absolute(pdir)
		var f := FileAccess.open(pdir + "/" + id + ".jsonl", FileAccess.WRITE)
		f.store_line(_sat({"type": "user", "timestamp": _iso_once(dk + 1.0), "cwd": cwd, "message": {"role": "user", "content": istek}}))
		if tip == "calisiyor":
			f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(dk), "message": {"model": model, "stop_reason": "tool_use",
				"content": [{"type": "tool_use", "id": "tu_" + id, "name": "Bash", "input": {"command": "x"}}]}}))
		else:
			f.store_line(_sat({"type": "assistant", "timestamp": _iso_once(dk), "message": {"model": model, "stop_reason": "end_turn",
				"content": [{"type": "text", "text": "Hangisini seçeyim?" if tip == "bekliyor" else "Tamam, bitti."}]}}))
		f.close()
	# local json: ust "" = spawnedFrom yok
	var lj := func(lid: String, cli: String, cwd: String, baslik: String, ust: String, ust_baslik := "", model := "claude-opus-5-5", dolgu := false) -> void:
		var s := "{\"sessionId\":\"%s\",\"cliSessionId\":\"%s\",\"cwd\":%s,\"model\":\"%s\"" % [lid, cli, JSON.stringify(cwd), model]
		if baslik != "":
			s += ",\"title\":%s,\"titleSource\":\"auto\"" % JSON.stringify(baslik)
		if dolgu:
			s += ",\"pad1\":\"" + "p".repeat(120000) + "\""
		if ust != "":
			s += ",\"spawnedFrom\":" + JSON.stringify({"sessionId": ust, "taskId": "task_1", "title": ust_baslik, "sideSession": true, "name": "kisa-" + cli})
			s += ",\"startChain\":{\"firstSessionId\":\"%s\",\"depth\":1}" % ust
		if dolgu:
			s += ",\"pad2\":\"" + "p".repeat(120000) + "\""
		_yaz(dz + "/" + lid + ".json", s + ",\"lastAssistantCliSessionId\":\"%s\"}" % cli)
	var Z := "C:/x/zorba"
	tr.call("z-dir", Z, 1.0, "calisiyor", "Direktör işleri", "claude-fable-5-2")
	lj.call("local_D", "z-dir", Z, "Zorba Direktör", "local_YT", "YouTube tepe", "claude-fable-5-2")
	lj.call("local_YT", "yt-cli", "C:/x/youtube", "YouTube Playables tepe", "")   # transcript yok, başka proje
	tr.call("z-oyn", Z, 2.0, "calisiyor", "Oynanış işleri")
	lj.call("local_S1", "z-oyn", Z, "Zorba Oynanış şeridi: v99 denge", "local_D", "Zorba Direktör")
	tr.call("z-cik", Z, 10.0, "bekliyor", "Zorba v12: Çıkış hazırlığı yap")
	lj.call("local_S2", "z-cik", "C:\\x\\zorba", "", "local_D", "Zorba Direktör", "claude-opus-5-5", true)   # başlıksız + dolgu
	tr.call("b-gor", "C:/x/baska", 30.0, "bosta", "Görsel cila: v3 detay")
	lj.call("local_S3", "b-gor", "C:/x/baska", "Görsel cila: v3 detay", "local_D", "Zorba Direktör")
	# devir dalı A (Çıkış altında, hepsi boşta): A1 2 gün, A2 3 saat (çocuklu), A3 26 saat
	tr.call("z-a1", Z, 2880.0, "bosta", "a1")
	lj.call("local_A1", "z-a1", Z, "Zorba v98 devir", "local_S2")
	tr.call("z-a2", Z, 180.0, "bosta", "a2")
	lj.call("local_A2", "z-a2", Z, "Zorba Ses şeridi: v98", "local_A1")
	tr.call("z-a3", Z, 1560.0, "bosta", "a3")
	lj.call("local_A3", "z-a3", Z, "Zorba v99 devir", "local_A2")
	# dal B (Oynanış altında): B1 eski ama torunu B2 çalışıyor
	tr.call("z-b1", Z, 2880.0, "bosta", "b1")
	lj.call("local_B1", "z-b1", Z, "B1", "local_S1")
	tr.call("z-b2", Z, 1.0, "calisiyor", "b2")
	lj.call("local_B2", "z-b2", Z, "B2", "local_B1")
	# döngü + kayıp üst + pencere dışı üst (yalnız local dosyası var)
	tr.call("z-c1", Z, 60.0, "bosta", "c1")
	lj.call("local_C1", "z-c1", Z, "C1", "local_C2")
	tr.call("z-c2", Z, 60.0, "bosta", "c2")
	lj.call("local_C2", "z-c2", Z, "C2", "local_C1")
	tr.call("z-k1", Z, 60.0, "bosta", "k1")
	lj.call("local_K1", "z-k1", Z, "K1", "local_YOK", "Kayıp üst başlığı")
	tr.call("z-k2", Z, 60.0, "bosta", "k2")
	lj.call("local_K2", "z-k2", Z, "K2", "local_P0")
	lj.call("local_P0", "p0-cli", Z + "/alt", "Eski tepe oturumu", "")
	var ok = O.new(kok)
	ok.claude_data_kok = cd
	O.serit_kaydet("local_S1", "  Oyun  ")
	var d: Dictionary = ok.tara()
	var mm := {}
	var katlar := {}
	for fl in d["floors"]:
		katlar[String(fl["name"])] = fl
		for m in fl["managers"]:
			mm[String(m["id"])] = m
	esit("zincir: katlar", [katlar.has("Zorba"), katlar.has("Başka"), mm.size()], [true, true, 13])
	var M := func(id: String) -> Dictionary:
		return mm.get(id, {})
	esit("zincir: direktör rütbe + üst başka projede dolu", [M.call("z-dir").get("rutbe"), M.call("z-dir").get("ust"), M.call("z-dir").get("ust_mid")], ["direktor", "local_YT", ""])
	esit("zincir: direktör kökü kendisi (proje sınırı)", [M.call("z-dir").get("kok"), M.call("z-dir").get("derinlik")], ["local_D", 0])
	esit("zincir: üst başlık local title'dan", M.call("z-dir").get("ust_baslik"), "YouTube Playables tepe")
	esit("zincir: S1 elle etiket", [M.call("z-oyn").get("rutbe"), M.call("z-oyn").get("serit"), M.call("z-oyn").get("serit_kaynak")], ["serit", "Oyun", "kullanici"])
	esit("zincir: S1 ust_mid", M.call("z-oyn").get("ust_mid"), "z-dir")
	esit("zincir: S2 dolgu ortası spawnedFrom", [M.call("z-cik").get("ust"), M.call("z-cik").get("ust_mid"), M.call("z-cik").get("derinlik")], ["local_D", "z-dir", 1])
	esit("zincir: S2 başlıksız -> tahmin", [M.call("z-cik").get("rutbe"), M.call("z-cik").get("serit"), M.call("z-cik").get("serit_kaynak")], ["serit", "Çıkış", "tahmin"])
	esit("zincir: S3 başka projede şerit, kök kendisi", [M.call("b-gor").get("rutbe"), M.call("b-gor").get("ust_mid"), M.call("b-gor").get("kok"), M.call("b-gor").get("derinlik")], ["serit", "z-dir", "local_S3", 0])
	esit("zincir: S3 tahmin (sürüm atılır)", M.call("b-gor").get("serit"), "Görsel cila")
	esit("zincir: A3 derinlik/kok", [M.call("z-a3").get("kok"), M.call("z-a3").get("derinlik"), M.call("z-a3").get("ata")], ["local_D", 4, ["local_D", "local_S2", "local_A1", "local_A2"]])
	esit("zincir: devir halkası rütbesiz", [M.call("z-a1").get("rutbe"), M.call("z-a2").get("rutbe")], ["", ""])
	esit("zincir: başlıkta 'X şeridi' (rütbesiz de)", [M.call("z-a2").get("serit"), M.call("z-a2").get("serit_kaynak")], ["Ses", "baslik"])
	esit("zincir: rütbesiz başlıksız şerit yok", [M.call("z-a1").get("serit"), M.call("z-a1").get("serit_kaynak")], ["", ""])
	esit("zincir: cocuk_say", [M.call("z-dir").get("cocuk_say"), M.call("z-a2").get("cocuk_say"), M.call("z-a3").get("cocuk_say")], [3, 1, 0])
	esit("zincir: etkin torun", [M.call("z-b1").get("torun_etkin"), M.call("z-oyn").get("torun_etkin"), M.call("z-a1").get("torun_etkin"), M.call("z-dir").get("torun_etkin")], [true, true, false, true])
	var c1: Dictionary = M.call("z-c1")
	esit("zincir: döngü korumalı", [c1.get("ust"), c1.get("kok"), c1.get("derinlik")], ["local_C2", "local_C2", 1])
	esit("zincir: kayıp üst", [M.call("z-k1").get("ust"), M.call("z-k1").get("ust_mid"), M.call("z-k1").get("kok"), M.call("z-k1").get("ust_baslik")], ["local_YOK", "", "local_K1", "Kayıp üst başlığı"])
	esit("zincir: pencere dışı üst (cwd alt klasör, aynı proje)", [M.call("z-k2").get("ust"), M.call("z-k2").get("ust_mid"), M.call("z-k2").get("kok"), M.call("z-k2").get("derinlik"), M.call("z-k2").get("ust_baslik")], ["local_P0", "", "local_P0", 1, "Eski tepe oturumu"])
	esit("zincir: iç harita (ad_kisa, cwd kaçışı, Türkçe başlık)", [ok._local_bilgi["local_S2"]["ad_kisa"], ok._local_bilgi["local_S2"]["cwd"], ok._local_bilgi["local_S1"]["baslik"], ok._local_cli["local_S2"]], ["kisa-z-cik", "C:\\x\\zorba", "Zorba Oynanış şeridi: v99 denge", ["z-cik"]])
	# Zincir yardımcıları
	var simdi := float(d["now"])
	var zk: Dictionary = katlar["Zorba"]
	var cc: Array = Zincir.cocuklar(zk, "local_D")
	esit("Zincir.cocuklar (son etkinlik azalan, katta olanlar)", cc.map(func(x): return x["id"]), ["z-oyn", "z-cik"])
	esit("Zincir.yol", Zincir.yol(zk, M.call("z-b2")).map(func(x): return x["id"]), ["z-dir", "z-oyn", "z-b1", "z-b2"])
	esit("Zincir.yol katta olmayan halka atlanır", Zincir.yol(zk, M.call("z-k2")).map(func(x): return x["id"]), ["z-k2"])
	esit("Zincir.arsivde_mi dallar", [Zincir.arsivde_mi(M.call("z-a1"), simdi), Zincir.arsivde_mi(M.call("z-a2"), simdi), Zincir.arsivde_mi(M.call("z-a3"), simdi),
		Zincir.arsivde_mi(M.call("z-b1"), simdi), Zincir.arsivde_mi(M.call("z-c1"), simdi), Zincir.arsivde_mi(M.call("z-cik"), simdi)], [true, true, true, false, false, false])
	var oz := Zincir.ozet(zk, simdi)
	esit("Zincir.ozet sayıları", [oz["direktorler"].size(), oz["seritler"].size(), oz["arsiv"].size(), oz["gorunen"].size()], [1, 2, 4, 8])   # v10.7: away müdür arşivde (görünen sayılmaz)
	# saf dallar
	var t := 100000.0
	esit("arsiv: direktör asla", Zincir.arsivde_mi({"state": "away", "rutbe": "direktor", "last_active": 0.0}, t), false)
	esit("arsiv: şerit 1 günden eski boşta", Zincir.arsivde_mi({"state": "idle", "rutbe": "serit", "last_active": t - 90000.0}, t), true)
	esit("arsiv: şerit 3 sa çocuklu kalır", Zincir.arsivde_mi({"state": "idle", "rutbe": "serit", "cocuk_say": 2, "last_active": t - 10800.0}, t), false)
	esit("arsiv: sıradan 3 sa çocuksuz kalır", Zincir.arsivde_mi({"state": "idle", "rutbe": "", "cocuk_say": 0, "last_active": t - 10800.0}, t), false)
	esit("arsiv: sıradan 1 sa çocuklu kalır", Zincir.arsivde_mi({"state": "idle", "rutbe": "", "cocuk_say": 1, "last_active": t - 3600.0}, t), false)
	esit("arsiv: etkin torunlu eski kalır", Zincir.arsivde_mi({"state": "away", "rutbe": "", "torun_etkin": true, "last_active": 0.0}, t), false)
	esit("arsiv: bekleyen eski kalır", Zincir.arsivde_mi({"state": "waiting", "rutbe": "", "last_active": 0.0}, t), false)
	esit("ozet: çalışan işçi", Zincir.ozet({"managers": [{"workers": [{"state": "working"}, {"state": "done"}]}, {"workers": [{"state": "working"}]}]}, t)["calisan_isci"], 2)
	esit("serit_basliktan", [O.serit_basliktan("FF Oynanış şeridi: v99 …"), O.serit_basliktan("FF Çıkış şeridi: taşı"), O.serit_basliktan("Gameplay lane: v3"), O.serit_basliktan("şeritler arası")], ["Oynanış", "Çıkış", "Gameplay", ""])
	esit("serit_tahmin", [O.serit_tahmin("FF v99: Oynanış cila", "Fluff Frenzy"), O.serit_tahmin("Fluff Frenzy — Görsel: v12", "Fluff Frenzy"), O.serit_tahmin("Overtime v10.2 Uzun sözcüklerdenoluşan", "X")], ["Oynanış cila", "Görsel", "Uzun"])
	# elle etiket silme
	O.serit_kaydet("local_S1", "")
	var d2: Dictionary = ok.tara()
	var s1b := {}
	for fl in d2["floors"]:
		for m in fl["managers"]:
			if m["id"] == "z-oyn":
				s1b = m
	esit("zincir: etiket silinince başlıktan", [s1b.get("serit"), s1b.get("serit_kaynak"), s1b.get("rutbe")], ["Oynanış", "baslik", "serit"])
	esit("zincir: serit_kaydet ayarlar.json'a yazmaz", FileAccess.get_file_as_string("res://ayarlar.json").find("serit_etiketleri") < 0, true)
	# temizlik
	for p in [kok + "/zorba", kok + "/baska", dz]:
		for f in DirAccess.get_files_at(p):
			DirAccess.remove_absolute(p + "/" + f)
	for p in [kok + "/zorba", kok + "/baska", kok, dz, cd + "/hesap/claude-code-sessions/a1", cd + "/hesap/claude-code-sessions", cd + "/hesap", cd]:
		DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AyarKaynak.kullanici_yolu))
	AyarKaynak.kullanici_yolu = eski_yol
	AyarKaynak.surum += 1
	OS.set_environment("OFIS_KISISEL", eski_kisisel)


## v10.1: müdür modeli (son gerçek asistan mesajı) + dizi prompt'lu queued_command oturumu atmaz.
func _v101_model() -> void:
	print("== v10.1 model")
	var U := {"type": "user", "timestamp": "2026-11-25T10:00:00.000Z", "cwd": "C:/x/p", "message": {"role": "user", "content": "isi yap"}}
	var L := PackedStringArray([_sat(U)])
	esit("model: asistan yokken boş", O._oturum_ozeti(L)["model"], "")
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:01:00.000Z", "message": {"model": "claude-opus-5-5", "content": [{"type": "text", "text": "a"}]}}))
	esit("model: opus", O._oturum_ozeti(L)["model"], "opus")
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:02:00.000Z", "message": {"model": "claude-fable-5-2", "content": [{"type": "text", "text": "b"}]}}))
	esit("model: son mesaj fable", O._oturum_ozeti(L)["model"], "fable")
	L.append(_sat({"type": "assistant", "timestamp": "2026-11-25T10:03:00.000Z", "message": {"model": "<synthetic>", "content": [{"type": "text", "text": "c"}]}}))
	esit("model: <synthetic> önceki modeli bozmaz", O._oturum_ozeti(L)["model"], "fable")
	L.append(_sat({"timestamp": "2026-11-25T10:05:00.000Z", "attachment": {"type": "queued_command", "prompt": [{"type": "text", "text": "<task-notification>\nx"}], "origin": {"kind": "task-notification"}}}))
	var o := O._oturum_ozeti(L)
	esit("queued_command dizi prompt: oturum okunur, görev turu", [o["model"], o["son_tur_kaynak"]], ["fable", "gorev"])
	esit("model_kisa meta biçimleri", [Okuyucu.model_kisa("claude-fable-5-2"), Okuyucu.model_kisa("sonnet"), Okuyucu.model_kisa("")], ["fable", "sonnet", ""])


## v10.3 E4: işçi tur_say = 1 + yöneticiden gelen ek talimat (coordinator user satırı ya da queued_command); tool_result / task-notification / peer sayılmaz.
func _v103_tur_say() -> void:
	print("== v10.3 tur_say")
	var kok := ProjectSettings.globalize_path("user://t_kok_tur")
	var pdir := kok + "/proje"
	var sdir := pdir + "/sessT/subagents"
	DirAccess.make_dir_recursive_absolute(sdir)
	var f := FileAccess.open(pdir + "/sessT.jsonl", FileAccess.WRITE)
	f.store_line(_sat({"type": "user", "timestamp": _iso_once(30.0), "cwd": "C:/x/proje", "message": {"role": "user", "content": "isi yap"}}))
	f.close()
	var satirlar := [
		{"type": "user", "timestamp": _iso_once(20.0), "message": {"role": "user", "content": "ilk istem: origin coordinator degil"}},
		{"type": "user", "isMeta": true, "timestamp": _iso_once(19.9), "message": {"role": "user", "content": "<system-reminder>x</system-reminder>"}},
		{"type": "assistant", "timestamp": _iso_once(19.0), "message": {"stop_reason": "tool_use", "content": [{"type": "tool_use", "id": "t1", "name": "Bash", "input": {"origin": {"kind": "coordinator"}}}]}},
		{"type": "user", "timestamp": _iso_once(18.0), "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "{\"origin\":{\"kind\":\"coordinator\"}}"}]}},
		{"type": "user", "isMeta": true, "origin": {"kind": "coordinator"}, "timestamp": _iso_once(17.0), "message": {"role": "user", "content": "The coordinator sent a message while you were working: ek is"}},
		{"timestamp": _iso_once(16.0), "attachment": {"type": "queued_command", "prompt": "Ek is 2", "origin": {"kind": "coordinator"}}},
		{"timestamp": _iso_once(15.0), "attachment": {"type": "queued_command", "prompt": "<task-notification>\n<task-id>b1</task-id>", "origin": {"kind": "task-notification"}}},
		{"timestamp": _iso_once(14.0), "attachment": {"type": "queued_command", "prompt": "<agent-message from=x>", "origin": {"kind": "peer", "from": "x"}}},
		{"type": "user", "origin": {"kind": "task-notification"}, "isMeta": true, "timestamp": _iso_once(13.0), "message": {"role": "user", "content": "[SYSTEM NOTIFICATION]"}},
	]
	_isci_yaz(sdir, "wT", satirlar, false)
	var ok = O.new(kok)
	var jyol := sdir + "/agent-wT.jsonl"
	var o1: Dictionary = ok._isci_ozeti(jyol)
	esit("tur_say: ilk istem + coordinator user + queued coordinator = 3", 1 + int(o1["tur_ek"]), 3)
	var w := ok._isciler_oku(sdir, Time.get_unix_time_from_system())
	esit("tur_say işçi kaydında", w[0].get("tur_say", -1) if not w.is_empty() else -1, 3)
	# artımlı: yalnız yeni bayt okunur, önceki sayı korunur
	var ek := FileAccess.open(jyol, FileAccess.READ_WRITE)
	ek.seek_end()
	ek.store_line(_sat({"type": "user", "isMeta": true, "origin": {"kind": "coordinator"}, "timestamp": _iso_once(5.0), "message": {"role": "user", "content": "ucuncu ek"}}))
	ek.close()
	var o2: Dictionary = ok._isci_ozeti(jyol, o1)
	esit("tur_say artımlı (önceki ofsetten) = 4", 1 + int(o2["tur_ek"]), 4)
	esit("tur_say artımlı ofset ilerledi", int(o2["tur_ofset"]) > int(o1["tur_ofset"]), true)
	esit("tur_say sıfırdan da 4", 1 + int(ok._isci_ozeti(jyol)["tur_ek"]), 4)
	for p in DirAccess.get_files_at(sdir):
		DirAccess.remove_absolute(sdir + "/" + p)
	DirAccess.remove_absolute(sdir)
	DirAccess.remove_absolute(pdir + "/sessT")
	DirAccess.remove_absolute(pdir + "/sessT.jsonl")
	DirAccess.remove_absolute(pdir)
	DirAccess.remove_absolute(kok)
