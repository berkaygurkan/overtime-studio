extends SceneTree
## v10.6 — "sürüyor · N dk" göstergesi (headless). godot --headless --path . --script res://tests/test_suruyor.gd
## Fikstür: tests/fixtures/suruyor/C--Anon-suruyor/ (anonim). Zaman damgaları "@T-<dk>@" yer tutucusudur: test çalışma anında
## GERÇEK şimdi'ye göre ISO'ya çevirip user://t_suruyor'a yazar (okuyucu dosya yaşına da bakar). Senaryolar:
##   s1 çalışan + arka plan komutu 14 dk   -> şerit "arka plan komutu · sürüyor · 14 dk" (ilk satır)
##   s2 bekliyor + arka plan komutu 20 dk  -> şerit soru satırından SONRA arka satırı; kart "… bekliyor · arkada sürüyor · 20 dk"
##   s3 bekliyor, arka plan yok            -> kartta sürüyor yok
##   s4 uzun Bash (arka plan değil) 3 dk   -> şerit "uzun komut · sürüyor · 3 dk"
##   s5 seçenekli soru + çalışan işçi 25 dk -> kart "Hizli / Guvenli · arkada sürüyor · 25 dk"
## Dile duyarsız: beklenen metinler Dil.t ile kurulur (TR ve EN 0 hata).
const KAYNAK := "res://tests/fixtures/suruyor"
const HEDEF := "user://t_suruyor"

var hata := 0
var say := 0
var now := 0.0

func kontrol(ad: String, ok: bool, ek := "") -> void:
	say += 1
	if ok:
		print("  ok ", ad)
	else:
		hata += 1
		print("  X ", ad, ("  [" + ek + "]") if ek != "" else "")

func yakin(a: float, b: float, tol := 3.0) -> bool:
	return absf(a - b) <= tol

## Kaynak klasörü yer tutucuları çözerek hedefe kopyalar.
func _kopyala(kaynak: String, hedef: String, rx: RegEx) -> void:
	DirAccess.make_dir_recursive_absolute(hedef)
	for d in DirAccess.get_directories_at(kaynak):
		_kopyala(kaynak + "/" + d, hedef + "/" + d, rx)
	for f in DirAccess.get_files_at(kaynak):
		if f.ends_with(".import"):
			continue
		var s := FileAccess.get_file_as_string(kaynak + "/" + f)
		var cikti := ""
		var son := 0
		for m in rx.search_all(s):
			cikti += s.substr(son, m.get_start() - son)
			cikti += Time.get_datetime_string_from_unix_time(int(now - float(m.get_string(1)) * 60.0)) + ".000Z"
			son = m.get_end()
		cikti += s.substr(son)
		var fw := FileAccess.open(hedef + "/" + f, FileAccess.WRITE)
		fw.store_string(cikti)
		fw.close()

func _sil(yol: String) -> void:
	for d in DirAccess.get_directories_at(yol):
		_sil(yol + "/" + d)
	for f in DirAccess.get_files_at(yol):
		DirAccess.remove_absolute(yol + "/" + f)
	DirAccess.remove_absolute(yol)

func _satir_bul(satirlar: Array, metin: String) -> int:
	for i in satirlar.size():
		if String(satirlar[i].get("m", "")) == metin:
			return i
	return -1

func _initialize() -> void:
	now = floorf(Time.get_unix_time_from_system())
	Bekleme.sahte_sn = now
	var kok := ProjectSettings.globalize_path(HEDEF)
	if DirAccess.dir_exists_absolute(kok):
		_sil(kok)
	var rx := RegEx.new()
	rx.compile("@T-([0-9.]+)@")
	_kopyala(KAYNAK, kok, rx)
	var veri: Dictionary = Okuyucu.new(kok).tara(now)
	var mm := {}
	var kat := {}
	for fl in veri.get("floors", []):
		for m in fl["managers"]:
			mm[String(m["id"])] = m
			kat[String(m["id"])] = fl
	print("== okuyucu (%d müdür)" % mm.size())
	kontrol("5 senaryo okundu", mm.size() == 5, str(mm.keys()))
	for k in ["s1_calisan_arka", "s2_bekliyor_arka", "s3_bekliyor_sade", "s4_uzun_komut", "s5_soru_isci"]:
		if not mm.has(k):
			print("  X eksik müdür ", k)
			hata += 1
			_bitir(kok)
			return
	var m1: Dictionary = mm["s1_calisan_arka"]
	var m2: Dictionary = mm["s2_bekliyor_arka"]
	var m3: Dictionary = mm["s3_bekliyor_sade"]
	var m4: Dictionary = mm["s4_uzun_komut"]
	var m5: Dictionary = mm["s5_soru_isci"]
	kontrol("s1 working + arka_plan", String(m1["state"]) == "working" and bool(m1.get("arka_plan", false)), String(m1["state"]))
	kontrol("s1 arka_ts = arka plan sonucunun zamanı (14,2 dk önce)", yakin(float(m1.get("arka_ts", 0.0)), now - 14.2 * 60.0), str(now - float(m1.get("arka_ts", 0.0))))
	kontrol("s2 waiting + arka_plan", String(m2["state"]) == "waiting" and bool(m2.get("arka_plan", false)), String(m2["state"]))
	kontrol("s2 arka_ts 20,2 dk önce", yakin(float(m2.get("arka_ts", 0.0)), now - 20.2 * 60.0))
	kontrol("s3 waiting, arka plan yok, arka_ts 0", String(m3["state"]) == "waiting" and not bool(m3.get("arka_plan", false)) and float(m3.get("arka_ts", -1.0)) == 0.0)
	kontrol("s4 working + bekleyen Bash (arka plan değil)", String(m4["state"]) == "working" and bool(m4.get("bekleyen_arac", false)) and String(m4.get("bekleyen_arac_ad", "")) == "Bash" and not bool(m4.get("arka_plan", false)))
	kontrol("s4 bekleyen_arac_ts 3,2 dk önce", yakin(float(m4.get("bekleyen_arac_ts", 0.0)), now - 3.2 * 60.0))
	var w5: Array = m5.get("workers", [])
	kontrol("s5 waiting (seçenekli soru) + 1 çalışan işçi", String(m5["state"]) == "waiting" and w5.size() == 1 and String(w5[0].get("state", "")) == "working", "%s %s" % [m5["state"], str(w5.size())])
	kontrol("s5 işçi started 25,3 dk önce", w5.size() == 1 and yakin(float(w5[0].get("started", 0.0)), now - 25.3 * 60.0))

	print("== Bekleme.suruyor_ts / metin")
	kontrol("s1 suruyor_ts = arka_ts", Bekleme.suruyor_ts(m1) == float(m1["arka_ts"]))
	kontrol("s3 suruyor_ts = 0", Bekleme.suruyor_ts(m3) == 0.0)
	kontrol("s4 suruyor_ts = bekleyen_arac_ts", Bekleme.suruyor_ts(m4) == float(m4["bekleyen_arac_ts"]))
	kontrol("s5 suruyor_ts = işçi started", w5.size() == 1 and Bekleme.suruyor_ts(m5) == float(w5[0]["started"]))
	kontrol("s5 isciler=false -> 0", Bekleme.suruyor_ts(m5, false) == 0.0)
	kontrol("en eski kaynak seçilir (arka 10 dk, işçi 30 dk -> 30 dk)", Bekleme.suruyor_ts({"arka_plan": true, "arka_ts": now - 600.0, "workers": [{"state": "working", "started": now - 1800.0}, {"state": "done", "started": now - 9000.0}]}) == now - 1800.0)
	kontrol("eski veri: arka_ts yoksa bekleyen_arac_ts", Bekleme.arka_ts({"arka_plan": true, "bekleyen_arac_ts": now - 120.0}) == now - 120.0)
	kontrol("metin: sürüyor · 14 dk", Bekleme.suruyor_metni(14.2 * 60.0) == Dil.t("sürüyor · %s") % (Dil.t("%d dk") % 14))
	kontrol("metin: 1 dk altı saniye", Bekleme.suruyor_metni(40.0) == Dil.t("sürüyor · %s") % (Dil.t("%d sn") % 40))

	print("== şerit satırları")
	var s := Serit.new()
	var it1: Dictionary = s._is_kur(kat["s1_calisan_arka"], m1, 1, now)
	var b1 := Dil.t("arka plan komutu · %s") % Bekleme.suruyor_metni(14.2 * 60.0)
	kontrol("s1 ilk satır '%s'" % b1, it1["satirlar"].size() > 0 and String(it1["satirlar"][0]["m"]) == b1, str(it1["satirlar"]))
	kontrol("s1 eski süresiz metin yok", _satir_bul(it1["satirlar"], Dil.t("arka planda komut çalışıyor")) < 0)
	var it2: Dictionary = s._is_kur(kat["s2_bekliyor_arka"], m2, 1, now)
	var b2 := Dil.t("arka plan komutu · %s") % Bekleme.suruyor_metni(20.2 * 60.0)
	var i2 := _satir_bul(it2["satirlar"], b2)
	kontrol("s2 bekliyorken arka satırı var '%s'" % b2, i2 >= 0, str(it2["satirlar"]))
	kontrol("s2 ilk satır soru/bekliyor satırı (arka satırı sonra)", i2 > 0 and String(it2["satirlar"][0]["tur"]) == "bekliyor")
	var it3: Dictionary = s._is_kur(kat["s3_bekliyor_sade"], m3, 1, now)
	var sur_kok := Dil.t("sürüyor · %s").split(" · ")[0]
	var it3_var := false
	for x in it3["satirlar"]:
		if String(x["m"]).find(sur_kok) >= 0:
			it3_var = true
	kontrol("s3 şeritte sürüyor yok", not it3_var)
	var it4: Dictionary = s._is_kur(kat["s4_uzun_komut"], m4, 1, now)
	var b4 := Dil.t("uzun komut · %s") % Bekleme.suruyor_metni(3.2 * 60.0)
	kontrol("s4 ilk satır '%s'" % b4, it4["satirlar"].size() > 0 and String(it4["satirlar"][0]["m"]) == b4, str(it4["satirlar"]))
	var it5: Dictionary = s._is_kur(kat["s5_soru_isci"], m5, 1, now)
	var i5 := -1
	for i in it5["satirlar"].size():
		if String(it5["satirlar"][i]["m"]).ends_with(" · " + Detay.fmt_dur(25.3 * 60.0)):
			i5 = i
	kontrol("s5 işçi satırı geçen süreyle (25 dk)", i5 >= 0, str(it5["satirlar"]))
	s.free()

	print("== olay + kart")
	var ol := Olaylar.new()
	var e2: Dictionary = ol._bilgi("bekliyor", m2, "Anon", "s2_bekliyor_arka")
	kontrol("s2 olay suruyor_ts = arka_ts", float(e2.get("suruyor_ts", 0.0)) == float(m2["arka_ts"]))
	var c2 := Kart.icerik(e2, now)
	var k2 := Kart.suruyor_metni(e2, now)
	kontrol("s2 kart metni '%s'" % k2, k2 == Dil.t("arkada %s") % Bekleme.suruyor_metni(20.2 * 60.0))
	var tam2 := Dil.t("%s bekliyor · %s") % [String(m2.get("ad", "")) if String(m2.get("ad", "")) != "" else Dil.t("Müdür"), k2]
	kontrol("s2 kart alt satırı ad + arkada sürüyor (sığmazsa yalnız süre)", String(c2["alt"]) == (tam2 if Yazi.olc(tam2, Kart.ALT_PX) <= Kart.ALT_W else k2), String(c2["alt"]))
	kontrol("s2 kart alt satırı sığıyor (%d px)" % int(Yazi.olc(String(c2["alt"]), Kart.ALT_PX)), Yazi.olc(String(c2["alt"]), Kart.ALT_PX) <= Kart.ALT_W)
	var e3: Dictionary = ol._bilgi("bekliyor", m3, "Anon", "s3_bekliyor_sade")
	var c3 := Kart.icerik(e3, now)
	kontrol("s3 olay suruyor_ts 0, kartta sürüyor yok", float(e3.get("suruyor_ts", -1.0)) == 0.0 and Kart.suruyor_metni(e3, now) == "" and String(c3["alt"]).find(sur_kok) < 0, String(c3["alt"]))
	var e5: Dictionary = ol._bilgi("bekliyor", m5, "Anon", "s5_soru_isci")
	var c5 := Kart.icerik(e5, now)
	var k5 := Dil.t("arkada %s") % Bekleme.suruyor_metni(25.3 * 60.0)
	kontrol("s5 kart: seçenekler + '%s'" % k5, String(c5["alt"]) == "Hizli / Guvenli · " + k5, String(c5["alt"]))
	var e1b: Dictionary = ol._bilgi("bitti", m1, "Anon", "s1_calisan_arka")
	kontrol("bitti olayında suruyor_ts 0", float(e1b.get("suruyor_ts", -1.0)) == 0.0)
	var uzun := {"tur": "bekliyor", "ad": "Bartholomew Maximilian Uzunisimoglu", "kat": "Anon", "secenekler": ["Birinci uzun seçenek", "İkinci uzun seçenek"], "zaman": now - 30.0, "suruyor_ts": now - 3 * 3600.0 - 300.0}
	var cu := Kart.icerik(uzun, now)
	kontrol("sığmayan seçenekler kısalır, süre kalır", String(cu["alt"]).ends_with("… · " + Kart.suruyor_metni(uzun, now)) and Yazi.olc(String(cu["alt"]), Kart.ALT_PX) <= Kart.ALT_W, String(cu["alt"]))
	var uzun_ad := {"tur": "bekliyor", "ad": "Bartholomew Maximilian Uzunisimoglu", "kat": "Anon", "zaman": now - 30.0, "suruyor_ts": now - 3 * 3600.0 - 300.0}
	kontrol("sığmayan ad satırı yalnız süreye düşer", String(Kart.icerik(uzun_ad, now)["alt"]) == Kart.suruyor_metni(uzun_ad, now))
	var ib := Kart.icerik({"tur": "isci_bitti", "ad": "Max", "kat": "Anon", "desc": "x", "sure": 600.0, "suruyor_ts": now - 900.0}, now)
	kontrol("işçi bitti kartı değişmez", String(ib["alt"]) == Dil.t("%s işini bitirdi · %s") % ["Max", Detay.fmt_dur(600.0)])
	_bitir(kok)

func _bitir(kok: String) -> void:
	_sil(kok)
	print("SONUC: %d kontrol, %d basarisiz" % [say, hata])
	quit(1 if hata > 0 else 0)
