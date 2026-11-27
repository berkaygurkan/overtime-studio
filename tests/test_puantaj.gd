extends SceneTree
## Puantaj birim testi (headless): godot --headless --path . --script res://tests/test_puantaj.gd
## Fikstür: tests/fixtures/puantaj/kok (node tests/fixtures/puantaj/uret.js ile üretilir). Zaman UTC, tz_sn = 0.
## Beklenen değerler elle hesaplıdır (ayrıntı: uret.js'deki zaman çizelgesi, T1..T7 turları, W1..W3 işçileri).
var hata := 0
const FIKSTUR := "res://tests/fixtures/puantaj/kok"
const TEST_KOK := "user://puantaj_test/kok"
const TEST_VERI := "user://puantaj_test/veri"
const D0 := "2026-11-23"
const AYAR := "user://puantaj_test/isim_ayar.json"
const D1 := "2026-11-24"
const D2 := "2026-11-25"

func esit(ad: String, a, b) -> void:
	if a != b:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

func yakin(ad: String, a: float, b: float, tol := 0.002) -> void:
	if absf(a - b) > tol:
		hata += 1
		print("  X ", ad, ": ", a, " != ", b)
	else:
		print("  ok ", ad)

func _kopyala(kaynak: String, hedef: String) -> int:
	var toplam := 0
	DirAccess.make_dir_recursive_absolute(hedef)
	var da := DirAccess.open(kaynak)
	for d in da.get_directories():
		toplam += _kopyala(kaynak + "/" + d, hedef + "/" + d)
	for f in da.get_files():
		var b := FileAccess.get_file_as_bytes(kaynak + "/" + f)
		var o := FileAccess.open(hedef + "/" + f, FileAccess.WRITE)
		o.store_buffer(b)
		o.close()
		toplam += b.size()
	return toplam

func _jsonl_bayt(yol: String) -> int:
	var t := 0
	var da := DirAccess.open(yol)
	for d in da.get_directories():
		t += _jsonl_bayt(yol + "/" + d)
	for f in da.get_files():
		if f.ends_with(".jsonl"):
			t += FileAccess.get_file_as_bytes(yol + "/" + f).size()
	return t

func _sil(yol: String) -> void:
	var da := DirAccess.open(yol)
	if da == null:
		return
	for d in da.get_directories():
		_sil(yol + "/" + d)
	for f in da.get_files():
		da.remove(f)
	DirAccess.remove_absolute(yol)

func _yeni(kok: String, veri: String) -> Puantaj:
	var p := Puantaj.new(kok, veri, "user://puantaj_test/yok_ayar.json")
	p.tz_sn = 0.0
	p.esik_sn = 600.0
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	p.okuyucu.sirketler = {"Alfa": ["alfa"]}
	p.okuyucu.ad_haritasi = {}
	return p

func _ekle(yol: String, metin: String) -> void:
	var f := FileAccess.open(yol, FileAccess.READ_WRITE)
	f.seek_end()
	f.store_string(metin)
	f.close()

func _satir_gama(ts: String, tip: String, uuid_no: int) -> String:
	if tip == "bitis":
		return "{\"parentUuid\":\"x\",\"isSidechain\":false,\"message\":{\"model\":\"claude-x\",\"id\":\"mz\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"bitti\"}],\"stop_reason\":\"end_turn\"},\"type\":\"assistant\",\"uuid\":\"00000000-0000-4000-8000-%012d\",\"timestamp\":\"%s\",\"cwd\":\"C:\\\\Test\\\\gama\",\"sessionId\":\"s2\"}\n" % [uuid_no, ts]
	return "{\"parentUuid\":\"x\",\"isSidechain\":false,\"message\":{\"model\":\"claude-x\",\"id\":\"mz\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[{\"type\":\"tool_use\",\"id\":\"tz\",\"name\":\"Bash\",\"input\":{}}],\"stop_reason\":\"tool_use\"},\"type\":\"assistant\",\"uuid\":\"00000000-0000-4000-8000-%012d\",\"timestamp\":\"%s\",\"cwd\":\"C:\\\\Test\\\\gama\",\"sessionId\":\"s2\"}\n" % [uuid_no, ts]

func _init() -> void:
	_sil("user://puantaj_test")
	var boyut := _kopyala(FIKSTUR, TEST_KOK)
	# Puantaj ayar dosyasına yazmamalı: kalıcı Isimler ayar dosyası kurulur, taramadan sonra baytlar ve havuz atamaları aynı olmalı
	DirAccess.make_dir_recursive_absolute("user://puantaj_test")
	var af := FileAccess.open(AYAR, FileAccess.WRITE)
	af.store_string("{\"x\":1}")
	af.close()
	var ayar_once := FileAccess.get_file_as_bytes(AYAR)
	Isimler.yukle(AYAR)
	var ma := Puantaj.mudur_adi_oku("Alfa")
	var mg := Puantaj.mudur_adi_oku("gama")
	var md := Puantaj.mudur_adi_oku("delta")
	esit("müdür adı: yazmayan sorgu (kayıt yok)", [ma, mg, md], ["Alfa müdürü", "gama müdürü", "delta müdürü"])
	esit("müdür adı: kayıtlı ad kullanılır", Puantaj.mudur_adi_oku("Fluff Frenzy"), "Geronimo")
	esit("fikstür kopyalandı", boyut > 100000, true)
	esit("müdür adları farklı", ma != mg, true)

	# ---- statik yardımcılar
	yakin("ts_bul (uuid sonrası)", Puantaj.ts_bul("{\"a\":{\"timestamp\":\"2026-01-01T00:00:00.000Z\"},\"uuid\":\"00000000-0000-4000-8000-000000000001\",\"timestamp\":\"2026-11-24T21:00:00.500Z\",\"cwd\":\"x\"}"), float(Time.get_unix_time_from_datetime_string("2026-11-24T21:00:00")) + 0.5, 0.001)
	esit("sınıf: insan", Puantaj.kullanici_sinifi("human", false, "merhaba"), "insan")
	esit("sınıf: komut", Puantaj.kullanici_sinifi("", false, "<command-name>/model"), "yok")
	esit("sınıf: meta", Puantaj.kullanici_sinifi("", true, "ne"), "yok")
	esit("sınıf: görev", Puantaj.kullanici_sinifi("task-notification", false, "<task-notification>"), "gorev")
	esit("sınıf: kesinti", Puantaj.kullanici_sinifi("", false, "[Request interrupted by user]"), "kes")
	esit("en yoğun saat", Puantaj.en_yogun_saat([0.0, 0.0, 0.0, 0.0, 1.0, 2.0, 3.0, 0.0] + range(88).map(func(_i): return 0.0)), "01:00–02:00")
	var pz := _yeni(TEST_KOK, TEST_VERI)
	pz.tz_sn = 10800.0
	esit("tarih_of tz+3", pz.tarih_of(float(Time.get_unix_time_from_datetime_string("2026-11-24T21:00:00"))), D2)
	pz.tz_sn = 0.0
	esit("hafta başı (çarşamba -> pazartesi)", pz.hafta_baslangici(D2), "2026-11-23")
	esit("tarih_ekle", pz.tarih_ekle("2026-11-30", 1), "2026-12-01")

	# ---- tam tarama
	var p := _yeni(TEST_KOK, TEST_VERI)
	p.tara_senkron()
	esit("ilk tarama: tüm jsonl baytları okundu", p.okunan_bayt, _jsonl_bayt(TEST_KOK))
	esit("okunan dosya (3 ana + 4 işçi)", p.okunan_dosya, 7)
	esit("Puantaj ayar dosyasına yazmadı (bayt aynı)", FileAccess.get_file_as_bytes(AYAR) == ayar_once, true)
	esit("Puantaj Isimler'de kalıcı atama yapmadı", [Isimler.havuz_atama.size(), Isimler.sira.size()], [0, 0])
	esit("Puantaj kullanıcı ayar dosyasını oluşturmadı", FileAccess.file_exists("user://puantaj_test/yok_ayar.json"), false)
	var g1 := p.gun(D1)
	esit("D1 sen_sn", g1["sen_sn"], 540)
	esit("D1 ekip_sn (T5 21:35'ten sonraki 14 dk boşluk sayılmaz)", g1["ekip_sn"], 2140)
	esit("D1 overtime_sn", g1["overtime_sn"], 1600)
	esit("D1 yokken_sn", g1["yokken_sn"], 1330)
	esit("D1 gece_sn", g1["gece_sn"], 660)
	esit("D1 mesaj", g1["mesaj"], 4)
	esit("D1 gorev", g1["gorev"], {"isci": 1, "adim": 3, "tur": 2})
	esit("D1 gorev_toplam", g1["gorev_toplam"], 4)
	esit("D1 rekor_eszaman", g1["rekor_eszaman"], 2)
	esit("D1 şirket Alfa", g1["sirket_dagilim"].get("Alfa"), {"ekip_sn": 1830, "gorev": 4})
	esit("D1 şirket gama", g1["sirket_dagilim"].get("gama"), {"ekip_sn": 310, "gorev": 0})
	esit("D1 şirket sayısı", g1["sirket_dagilim"].size(), 2)
	esit("D1 müdür Alfa sn", g1["calisan"][ma]["sn"], 630)
	esit("D1 müdür Alfa adım", g1["calisan"][ma]["adim"], 3)
	esit("D1 müdür Alfa araç", g1["calisan"][ma]["arac"], 3)
	esit("D1 müdür Alfa verilen iş", g1["calisan"][ma]["verilen_is"], 2)
	esit("D1 Max", [g1["calisan"]["Max"]["sn"], g1["calisan"]["Max"]["gorev"], g1["calisan"]["Max"]["arac"], g1["calisan"]["Max"]["araclar"]], [600, 1, 3, {"Edit": 2, "Bash": 1}])
	esit("D1 Max şirketler", g1["calisan"]["Max"]["sirketler"], {"Alfa": 600})
	esit("D1 Ada (gece yarısı bölünür)", [g1["calisan"]["Ada"]["sn"], g1["calisan"]["Ada"]["gorev"], g1["calisan"]["Ada"]["arac"]], [600, 0, 1])
	esit("D1 müdür gama", [g1["calisan"][mg]["sn"], g1["calisan"][mg]["arac"], g1["calisan"][mg]["tur"]], [310, 1, "mudur"])
	yakin("D1 yoğunluk 21:00 kovası", g1["yogunluk_egri"][84], 1.3)
	yakin("D1 yoğunluk 21:15 kovası", g1["yogunluk_egri"][85], 0.0)
	yakin("D1 yoğunluk 21:30 kovası", g1["yogunluk_egri"][86], 0.3444)
	yakin("D1 yoğunluk 21:45 kovası", g1["yogunluk_egri"][87], 0.0)
	yakin("D1 yoğunluk 23:45 kovası", g1["yogunluk_egri"][95], 0.7333)
	esit("D1 en yoğun saat", g1["en_yogun_saat"], "21:00–22:00")
	esit("D1 çalışan sırası (en çok sn ilk)", g1["calisan_sira"][0]["ad"], ma)
	# ---- D0: aktif süre kuralları (uzun araç, boşluk, yeniden uyandırılan işçi)
	var g0 := p.gun(D0)
	esit("D0 sen_sn", g0["sen_sn"], 360)
	esit("D0 ekip_sn (2460 + 60 + 3620 + işçi 480)", g0["ekip_sn"], 6620)
	esit("D0 overtime/yokken/gece", [g0["overtime_sn"], g0["yokken_sn"], g0["gece_sn"]], [6260, 6320, 0])
	esit("D0 gorev", g0["gorev"], {"isci": 1, "adim": 0, "tur": 3})
	esit("D0 rekor_eszaman", g0["rekor_eszaman"], 2)
	esit("D0 müdür delta: uzun araç 40 dk sayıldı, 29 dk boşluk 0, 2 sa araç en çok 60 dk", g0["calisan"][md]["sn"], 6140)
	esit("D0 yeniden uyandırılan işçi Max: 5 sa uyku sayılmadı", [g0["calisan"]["Max"]["sn"], g0["calisan"]["Max"]["gorev"]], [480, 1])
	yakin("D0 yoğunluk 11:00 (uzun araç tam kova)", g0["yogunluk_egri"][44], 1.0)
	yakin("D0 yoğunluk 12:30 (boşluk sayılmadı)", g0["yogunluk_egri"][50], 0.0)
	esit("D0 en yoğun saat", g0["en_yogun_saat"], "13:00–14:00")
	var g2 := p.gun(D2)
	esit("D2 sen_sn", g2["sen_sn"], 420)
	esit("D2 ekip_sn", g2["ekip_sn"], 2760)
	esit("D2 overtime_sn", g2["overtime_sn"], 2340)
	esit("D2 yokken_sn", g2["yokken_sn"], 2100)
	esit("D2 gece_sn", g2["gece_sn"], 2760)
	esit("D2 mesaj", g2["mesaj"], 2)
	esit("D2 gorev", g2["gorev"], {"isci": 1, "adim": 2, "tur": 2})
	esit("D2 rekor_eszaman", g2["rekor_eszaman"], 3)
	esit("D2 şirket Alfa", g2["sirket_dagilim"].get("Alfa"), {"ekip_sn": 1320, "gorev": 3})
	esit("D2 şirket gama", g2["sirket_dagilim"].get("gama"), {"ekip_sn": 1440, "gorev": 0})
	esit("D2 müdür Alfa", [g2["calisan"][ma]["sn"], g2["calisan"][ma]["gorev"], g2["calisan"][ma]["arac"], g2["calisan"][ma]["verilen_is"]], [720, 2, 2, 0])
	esit("D2 Ada", [g2["calisan"]["Ada"]["sn"], g2["calisan"]["Ada"]["gorev"], g2["calisan"]["Ada"]["arac"]], [600, 1, 1])
	esit("D2 Pip", [g2["calisan"]["Pip"]["sn"], g2["calisan"]["Pip"]["gorev"], g2["calisan"]["Pip"]["arac"], g2["calisan"]["Pip"]["araclar"]], [600, 0, 4, {"Read": 3, "Glob": 1}])
	esit("D2 müdür gama", [g2["calisan"][mg]["sn"], g2["calisan"][mg]["arac"], g2["calisan"][mg]["verilen_is"]], [840, 2, 1])
	yakin("D2 yoğunluk 00:00", g2["yogunluk_egri"][0], 2.0667)
	yakin("D2 yoğunluk 00:15", g2["yogunluk_egri"][1], 0.3333)
	yakin("D2 yoğunluk 00:30", g2["yogunluk_egri"][2], 0.6667)
	esit("D2 en yoğun saat", g2["en_yogun_saat"], "00:00–01:00")
	esit("boş gün iskeleti", p.gun("2026-01-01")["ekip_sn"], 0)

	# ---- aralık / hafta / ay / son7 / ayın çalışanı
	var a := p.aralik(D1, D2)
	esit("aralık sen", a["sen_sn"], 960)
	esit("aralık ekip", a["ekip_sn"], 4900)
	esit("aralık overtime", a["overtime_sn"], 3940)
	esit("aralık yokken", a["yokken_sn"], 3430)
	esit("aralık gece", a["gece_sn"], 3420)
	esit("aralık gorev", a["gorev"], {"isci": 2, "adim": 5, "tur": 4})
	esit("aralık rekor", a["rekor_eszaman"], 3)
	esit("aralık günler", a["gunler"].size(), 2)
	esit("aralık şirket sırası", [a["sirket_sira"][0]["sirket"], a["sirket_sira"][0]["ekip_sn"]], ["Alfa", 3150])
	var h := p.hafta()
	esit("hafta ekip (Pzt–bugün, D0 dahil)", h["ekip_sn"], 11520)
	esit("hafta günleri", h["gunler"].size(), 3)
	esit("ay ekip", p.ay()["ekip_sn"], 11520)
	esit("bugün ekip", p.bugun()["ekip_sn"], 2760)
	var s7 := p.son7()
	esit("son7 uzunluk", s7.size(), 7)
	esit("son7 son gün", s7[6], {"tarih": D2, "sen_sn": 420, "ekip_sn": 2760})
	esit("son7 önceki gün", s7[5], {"tarih": D1, "sen_sn": 540, "ekip_sn": 2140})
	esit("son7 D0", s7[4], {"tarih": D0, "sen_sn": 360, "ekip_sn": 6620})
	esit("ayın çalışanı", p.ayin_calisani("2026-11"), {"ad": "Ada", "gorev": 1, "sn": 1200})
	esit("ayın çalışanı (boş ay)", p.ayin_calisani("2026-10"), {})

	# ---- kariyer
	var km := p.kariyer("Max")
	esit("kariyer Max görev", km["gorev"], {"toplam": 2, "hafta": 2, "bugun": 0})
	esit("kariyer Max sn/ort/araç", [km["sn_toplam"], km["ort_gorev_sn"], km["arac_cagrisi"]], [1080, 540, 3])
	esit("kariyer Max şirket", km["sirketler"], [{"sirket": "Alfa", "sn": 600}, {"sirket": "delta", "sn": 480}])
	esit("kariyer Max son görev", km["son_gorevler"], [{"baslik": "Build thing", "sn": 600, "sirket": "Alfa"}, {"baslik": "Rewoke job", "sn": 480, "sirket": "delta"}])
	esit("kariyer Max araç/unvan", [km["sevdigi_arac"], km["unvan"]], ["Edit", Dil.t("Kod cerrahı")])
	var kp := p.kariyer("Pip")
	esit("kariyer Pip (bitmemiş işçi görev sayılmaz)", [kp["gorev"]["toplam"], kp["sn_toplam"], kp["arac_cagrisi"], kp["son_gorevler"].size()], [0, 600, 4, 0])
	esit("kariyer Pip unvan", kp["unvan"], Dil.t("Okuma kurdu"))
	var kmu := p.kariyer(ma)
	esit("kariyer müdür", [kmu["tur"], kmu["gorev"]["toplam"], kmu["arac_cagrisi"]], ["mudur", 5, 5])
	esit("kariyer müdür son görevler", [kmu["son_gorevler"][0]["baslik"], kmu["son_gorevler"][1]["baslik"]], ["Big job", "Build thing"])
	esit("kariyer bilinmeyen", p.kariyer("Yok")["bulundu"], false)

	# ---- CSV
	var csv_yol := "user://puantaj_test/cikti/puantaj.csv"
	esit("csv_kaydet", p.csv_kaydet(csv_yol), true)
	var satirlar := FileAccess.get_file_as_string(csv_yol).strip_edges().split("\n")
	esit("csv satır sayısı", satirlar.size(), 4)
	esit("csv D0 satırı", satirlar[1], "23.11.2026;6;110;104;105;0;1;0;3;13:00–14:00;2;0;0")
	esit("csv D1 satırı", satirlar[2], "24.11.2026;9;36;27;22;11;1;3;2;21:00–22:00;2;0;0")
	esit("csv D2 satırı", satirlar[3], "25.11.2026;7;46;39;35;46;1;2;2;00:00–01:00;3;0;0")
	var bas := FileAccess.get_file_as_bytes(csv_yol).slice(0, 3)
	esit("csv UTF-8 BOM (Excel Türkçe karakter)", bas == PackedByteArray([0xEF, 0xBB, 0xBF]), true)
	esit("csv başlık Türkçe + noktalı virgül", satirlar[0] == Puantaj.csv_baslik() and satirlar[0].split(";").size() == 13 and (Dil.en_mi() or satirlar[0].contains("Tarih;Sen (dk);Ekip (dk)")), true)
	# v10: İngilizce CSV başlığı; sütun değerleri ve biçim dilden bağımsız
	var dil0 := Dil.kod
	Dil.kod = "en"
	Dil.yenile()
	var csv_yol_en := "user://puantaj_test/cikti/puantaj_en.csv"
	esit("csv_kaydet (en)", p.csv_kaydet(csv_yol_en), true)
	var satirlar_en := FileAccess.get_file_as_string(csv_yol_en).strip_edges().split("\n")
	esit("csv başlık İngilizce", satirlar_en[0].contains("Date;You (min);Team (min);Overtime (min)"), true)
	esit("csv başlık İngilizce: sütun sayısı aynı", satirlar_en[0].split(";").size(), satirlar[0].split(";").size())
	esit("csv en: D1 satırı değişmedi", satirlar_en[2], satirlar[2])
	Dil.kod = dil0
	Dil.yenile()

	# ---- artımlı okuma
	p.tara_senkron()
	esit("değişiklik yok -> 0 bayt okunur", [p.okunan_bayt, p.okunan_dosya], [0, 0])
	var gama_yol := TEST_KOK + "/C--Test-gama/s2222222-0000-4000-8000-000000000002.jsonl"
	var asil := FileAccess.get_file_as_bytes(gama_yol)
	var ek1 := _satir_gama("2026-11-25T00:30:00.000Z", "bitis", 900)
	_ekle(gama_yol, ek1)
	p.tara_senkron()
	esit("artımlı: yalnız eklenen bayt okunur", p.okunan_bayt, ek1.to_utf8_buffer().size())
	esit("artımlı: yalnız bir dosya", p.okunan_dosya, 1)
	var g2b := p.gun(D2)
	esit("artımlı: D2 ekip +300 (açık tur kapandı)", g2b["ekip_sn"], 3060)
	esit("artımlı: D2 yokken +300", g2b["yokken_sn"], 2400)
	esit("artımlı: D2 tur +1", g2b["gorev"]["tur"], 3)
	esit("artımlı: D2 gama müdür sn", g2b["calisan"][mg]["sn"], 1140)
	yakin("artımlı: D2 yoğunluk 00:15", g2b["yogunluk_egri"][1], 0.6667)
	esit("artımlı: D1 değişmedi", p.gun(D1)["ekip_sn"], 2140)
	# yarım satır: tamamlanana kadar tüketilmez
	var ek2 := _satir_gama("2026-11-25T00:31:00.000Z", "arac", 901)
	_ekle(gama_yol, ek2.substr(0, 120))
	p.tara_senkron()
	esit("yarım satır: araç sayısı aynı", p.gun(D2)["calisan"][mg]["arac"], 2)
	_ekle(gama_yol, ek2.substr(120))
	p.tara_senkron()
	esit("satır tamamlandı: araç +1", p.gun(D2)["calisan"][mg]["arac"], 3)
	esit("satır tamamlandı: yarım satır yeniden okundu", p.okunan_bayt, ek2.to_utf8_buffer().size())
	# dosya küçülürse sıfırdan
	var f := FileAccess.open(gama_yol, FileAccess.WRITE)
	f.store_buffer(asil)
	f.close()
	p.tara_senkron()
	esit("küçülen dosya: sıfırdan okundu", p.okunan_bayt, asil.size())
	esit("küçülen dosya: D2 ekip eski değer", p.gun(D2)["ekip_sn"], 2760)
	esit("küçülen dosya: D2 gama araç eski değer", p.gun(D2)["calisan"][mg]["arac"], 2)

	# ---- eşik değişimi tüm günleri yeniden hesaplar
	p.esik_sn = 100.0
	p._tam_hesap = true
	p.tara_senkron()
	esit("eşik 100: D1 sen", p.gun(D1)["sen_sn"], 420)
	esit("eşik 100: D2 sen", p.gun(D2)["sen_sn"], 300)
	esit("eşik 100: kayıtlar yeniden okundu", p.okunan_dosya, 7)
	p.esik_sn = 600.0
	p.tara_senkron()
	esit("eşik geri: D1 sen", p.gun(D1)["sen_sn"], 540)
	esit("eşik geri: D1 ekip eski değer", p.gun(D1)["ekip_sn"], 2140)

	# ---- gün sonu olayı (Olaylar.gun_sonu_kontrol)
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	esit("gün sonu: 10:00'da yok", Olaylar.gun_sonu_kontrol(p, {"floors": []}).size(), 0)
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T23:30:00"))
	var gs := Olaylar.gun_sonu_kontrol(p, {"floors": []})
	esit("gün sonu: 23:30'da bir olay", gs.size(), 1)
	esit("gün sonu: metin", gs[0]["metin"] if gs.size() > 0 else "", Dil.t("Günün özeti: ") + Dil.t("sen ≈%s sa, ekip ≈%s sa · %d görev") % ["0.1" if Dil.en_mi() else "0,1", "0.8" if Dil.en_mi() else "0,8", 3] + " · " + Dil.t("en çalışkan: %s") % "Ada")
	esit("gün sonu: ikinci çağrıda yok (bildirildi)", Olaylar.gun_sonu_kontrol(p, {"floors": []}).size(), 0)
	esit("gün sonu: işaretlendi", p.bildirildi_mi(D2), true)
	p.gun_sonu_acik = false
	p._bildirildi.erase(D2)
	esit("gün sonu: ayar kapalıysa yok", Olaylar.gun_sonu_kontrol(p, {"floors": []}).size(), 0)
	p.gun_sonu_acik = true
	p.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))

	# ---- kalıcılık: önbellek + gün dosyaları
	p.kaydet()
	var p2 := _yeni(TEST_KOK, TEST_VERI)
	p2.tara_senkron()
	esit("önbellekten: 0 bayt okunur", p2.okunan_bayt, 0)
	esit("önbellekten: D1 ekip", p2.gun(D1)["ekip_sn"], 2140)
	esit("önbellekten: D2 yoğunluk eğrisi", p2.gun(D2)["yogunluk_egri"].size(), 96)
	esit("önbellekten: kariyer", p2.kariyer("Max")["gorev"]["toplam"], 2)
	DirAccess.make_dir_recursive_absolute("user://puantaj_test/bos")
	DirAccess.remove_absolute(TEST_VERI + "/dosyalar.json")
	var p3 := Puantaj.new("user://puantaj_test/bos", TEST_VERI, "user://puantaj_test/yok_ayar.json")
	p3.tz_sn = 0.0
	p3.tara_senkron()
	esit("kaynak yok: gün dosyası korunur D1", p3.gun(D1)["ekip_sn"], 2140)
	esit("kaynak yok: gün dosyası korunur D2", p3.gun(D2)["ekip_sn"], 2760)
	esit("kaynak yok: gün listesi", p3.gunler_listesi(), [D0, D1, D2])
	p3.bildirildi_isaretle(D1)
	var p4 := Puantaj.new("user://puantaj_test/bos", TEST_VERI, "user://puantaj_test/yok_ayar.json")
	p4.yukle()
	esit("bildirildi işareti kalıcı", [p4.bildirildi_mi(D1), p4.bildirildi_mi("2026-01-01")], [true, false])

	# ---- iş parçacığında ilk tarama (ana döngü donmaz) + hazir sinyali
	var p5 := _yeni(TEST_KOK, "user://puantaj_test/veri5")
	var sinyal := [false]
	p5.hazir.connect(func(): sinyal[0] = true)
	p5.baslat()
	var t0 := Time.get_ticks_msec()
	while not p5.hazir_mi and Time.get_ticks_msec() - t0 < 20000:
		OS.delay_msec(5)
		p5.isle()
	esit("thread: hazır", p5.hazir_mi, true)
	esit("thread: hazir sinyali", sinyal[0], true)
	esit("thread: sonuç aynı (D1 ekip)", p5.gun(D1)["ekip_sn"], 2140)
	esit("thread: ilerleme 1", p5.ilerleme, 1.0)
	p5.kapat()

	# ---- v9b: şirket dağılımı yeni eşlemeyi kullanır (içerik sinyalleri + cwd parçaları), imza eşleme değişince değişir
	var vk := "user://puantaj_test/kok9"
	var oturumlar := [
		["andor_a", "C:\\\\Users\\\\pc\\\\atlas", "selam dostum turizm sitesi"],
		["baska_b", "C:\\\\Users\\\\pc\\\\atlas", "baska-site örnek sayfaları ekle"],
		["bilardo_c", "C:\\\\Users\\\\pc\\\\OneDrive\\\\Desktop\\\\game", "yahoo da bilardo gibi oyunlar vardı"],
		["front_d", "C:\\\\Users\\\\pc\\\\shop\\\\market-suite\\\\frontend", "usage sayfası"],
		["scratch_e", "C:\\\\Users\\\\pc\\\\scratch-2026-11-18-e1b523", "rapor analizi"],
	]
	for o in oturumlar:
		var pd := vk + "/pdir_" + String(o[0])
		DirAccess.make_dir_recursive_absolute(pd)
		var jf := FileAccess.open(pd + "/" + String(o[0]) + ".jsonl", FileAccess.WRITE)
		jf.store_string("{\"parentUuid\":null,\"isSidechain\":false,\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"" + String(o[2]) + "\"},\"uuid\":\"00000000-0000-4000-8000-000000000001\",\"timestamp\":\"" + D2 + "T09:00:00.000Z\",\"cwd\":\"" + String(o[1]) + "\",\"sessionId\":\"" + String(o[0]) + "\"}\n")
		jf.store_string("{\"parentUuid\":\"x\",\"isSidechain\":false,\"message\":{\"model\":\"claude-x\",\"id\":\"m1\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"tamam\"}],\"stop_reason\":\"end_turn\"},\"type\":\"assistant\",\"uuid\":\"00000000-0000-4000-8000-000000000002\",\"timestamp\":\"" + D2 + "T09:05:00.000Z\",\"cwd\":\"" + String(o[1]) + "\",\"sessionId\":\"" + String(o[0]) + "\"}\n")
		jf.close()
	var pv := Puantaj.new(vk, "user://puantaj_test/veri9", "user://puantaj_test/yok_ayar.json")
	pv.tz_sn = 0.0
	pv.simdi_sn = float(Time.get_unix_time_from_datetime_string(D2 + "T10:00:00"))
	pv.okuyucu.oturum_sirket = {}
	pv.tara_senkron()
	var sc: Dictionary = pv._sirket_coz()
	var adlar_v: Array = sc.values()
	adlar_v.sort()
	if "res://ayarlar_kisisel.json" in AyarKaynak.dosyalar():
		esit("puantaj v9b: şirketler (atlas klasörü -> Serbest Masa, baska-site içeriği -> Başka, ilk istek bilardo -> Chalk & Felt, frontend -> MarketSuite)",
			adlar_v, ["Başka", "Chalk & Felt", "Diğer", "MarketSuite", "Serbest Masa"])
	else:
		print("  ATLANDI: puantaj v9b: şirketler (kişisel eşleme yok)")
	# Okuyucu (katlar) ile Puantaj aynı şirketi vermeli; gizli klasör Puantaj'da "Diğer", katlarda yok
	var okx := Okuyucu.new(vk)
	okx.oturum_sirket = {}
	var dx: Dictionary = okx.tara()
	var kat_of := {}
	for fl in dx["floors"]:
		for mm in fl["managers"]:
			kat_of[String(mm["id"])] = String(fl["name"])
	var pz_of := {}
	for yol_k in sc:
		pz_of[String(yol_k).get_file().get_basename()] = String(sc[yol_k])
	for id_k in ["andor_a", "baska_b", "bilardo_c", "front_d"]:
		esit("okuyucu = puantaj şirketi (" + id_k + ")", [kat_of.get(id_k, "?"), pz_of.get(id_k, "?")], [pz_of.get(id_k, "!"), pz_of.get(id_k, "!")])
	esit("gizli: scratch katlarda görünmez", kat_of.has("scratch_e"), false)
	esit("gizli: scratch Puantaj'da Diğer", pz_of.get("scratch_e", ""), "Diğer")
	var imza_once := pv._imza()
	pv.okuyucu.oturum_sirket = {"andor_a": "Ortak Ofis"}
	esit("puantaj v9b: elle eşleme imzayı değiştirir (önbellek yeniden hesaplanır)", pv._imza() != imza_once, true)
	_sil(vk)

	esit("koşu sonunda ayar dosyası hâlâ aynı", FileAccess.get_file_as_bytes(AYAR) == ayar_once, true)
	esit("koşu sonunda havuz ataması yok", Isimler.havuz_atama.size(), 0)
	_sil("user://puantaj_test")
	_token_testleri()
	print("SONUC: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)


# ---------------------------------------------------------------- v10.3 token defteri
func _tsat(sid: String, ts: String, rid: String, model: String, v: Array) -> String:
	return ("{\"parentUuid\":\"x\",\"isSidechain\":false,\"message\":{\"model\":\"%s\",\"id\":\"msg_%s\",\"type\":\"message\",\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"t\"}]," +
		"\"stop_reason\":\"tool_use\",\"usage\":{\"input_tokens\":%d,\"cache_creation_input_tokens\":%d,\"cache_read_input_tokens\":%d,\"output_tokens\":%d,\"iterations\":[{\"input_tokens\":999}]}}," +
		"\"requestId\":\"%s\",\"type\":\"assistant\",\"uuid\":\"u\",\"timestamp\":\"%s\",\"cwd\":\"C:\\Test\\alfa\",\"sessionId\":\"%s\"}\n") % [model, rid, v[0], v[1], v[2], v[3], rid, ts, sid]


func _yaz_dosya(yol: String, metin: String) -> void:
	DirAccess.make_dir_recursive_absolute(yol.get_base_dir())
	var f := FileAccess.open(yol, FileAccess.WRITE)
	f.store_string(metin)
	f.close()


func _token_testleri() -> void:
	print("== v10.3 token defteri")
	const K := "user://puantaj_test/tok_kok"
	const V := "user://puantaj_test/tok_veri"
	_sil("user://puantaj_test")
	var ana := K + "/proj/S1.jsonl"
	_yaz_dosya(ana,
		_tsat("S1", D1 + "T10:00:00.000Z", "r1", "claude-opus-5-5", [10, 100, 1000, 5]) +
		_tsat("S1", D1 + "T10:00:01.000Z", "r1", "claude-opus-5-5", [10, 100, 1000, 5]) +    # bölünmüş istek: bir kez
		_tsat("S1", D1 + "T10:05:00.000Z", "r2", "<synthetic>", [7, 7, 7, 7]) +             # sentetik: atla
		_tsat("S1", D1 + "T10:06:00.000Z", "r3", "claude-opus-5-5", [0, 0, 0, 0]) +          # dört alan 0: atla
		_tsat("S0", D1 + "T11:00:00.000Z", "rk", "claude-opus-5-5", [1000, 0, 0, 0]) +       # fork kopyası (başka oturumun satırı): atla
		_tsat("S1", D1 + "T23:59:00.000Z", "r4", "claude-opus-5-5", [1, 0, 0, 9]) +
		_tsat("S1", D2 + "T00:01:00.000Z", "r5", "claude-sonnet-5-5", [2, 20, 200, 3]))     # gün sınırı: D2
	var sd := K + "/proj/S1/subagents"
	_yaz_dosya(sd + "/agent-w1.jsonl",
		_tsat("S1", D1 + "T12:00:00.000Z", "w1", "claude-sonnet-5-5", [3, 30, 300, 7]) +
		_tsat("S1", D1 + "T12:00:01.000Z", "w1", "claude-sonnet-5-5", [3, 30, 300, 7]))
	_yaz_dosya(sd + "/agent-w1.meta.json", "{\"agentType\":\"uygulayici\",\"finished\":true}")
	var p := _yeni(K, V)
	p.tara_senkron()
	var g1: Dictionary = p.token_gun(D1)
	esit("token D1 toplam {token,cr,istek}", [g1["toplam"]["token"], g1["toplam"]["cr"], g1["toplam"]["istek"]], [165, 1300, 3])
	esit("token D1 in/cc/out", [g1["toplam"]["in"], g1["toplam"]["cc"], g1["toplam"]["out"]], [14, 130, 21])
	esit("token D1 yönetici/işçi", [g1["yonetici"]["token"], g1["isci"]["token"], g1["yonetici"]["cr"], g1["isci"]["cr"]], [125, 40, 1000, 300])
	esit("token D1 model", [g1["model"]["opus"]["token"], g1["model"]["sonnet"]["token"], g1["model"].has("diger")], [125, 40, false])
	esit("token D1 oturum S1", g1["oturum"].get("S1", {}), {"token": 165, "cr": 1300, "isci_token": 40, "yonetici_token": 125, "model": "opus", "sirket": g1["oturum"]["S1"]["sirket"], "teslim": 1})
	esit("token D1 şirket tek satır = toplam", g1["sirket"].values().map(func(x): return x["token"]), [165])
	esit("token_oturum kısayolu", p.token_oturum("S1", D1)["isci_token"], 40)
	esit("token_oturum yok -> sıfır", p.token_oturum("YOK", D1)["token"], 0)
	var g2: Dictionary = p.token_gun(D2)
	esit("token D2 (gün sınırı 00:01)", [g2["toplam"]["token"], g2["toplam"]["cr"], g2["toplam"]["istek"], g2["oturum"]["S1"]["model"]], [25, 200, 1, "sonnet"])
	esit("token_bugun = D2 (sahte şimdi)", p.token_bugun()["toplam"]["token"], 25)
	esit("token_aralik D1..D2", p.token_aralik(D1, D2)["toplam"]["token"], 190)
	esit("token_hafta (Pzt 23.11–25.11)", p.token_hafta()["toplam"]["token"], 190)
	# artımlı: son isteğin bölünmüş devamı + yeni istek
	_ekle(ana, _tsat("S1", D2 + "T00:01:02.000Z", "r5", "claude-sonnet-5-5", [2, 20, 200, 3]) + _tsat("S1", D2 + "T01:00:00.000Z", "r6", "claude-haiku-4-5", [4, 0, 0, 6]))
	p.tara_senkron()
	esit("artımlı: yalnız yeni bayt okundu", p.okunan_dosya, 1)
	esit("artımlı: bölünmüş devam çift sayılmaz, yeni istek eklenir", [p.token_gun(D2)["toplam"]["token"], p.token_gun(D2)["toplam"]["istek"], p.token_gun(D2)["model"].has("haiku")], [35, 2, true])
	esit("artımlı: D1 değişmedi", p.token_gun(D1)["toplam"]["token"], 165)
	# CSV: sona token + önbellek sütunu
	var csv := "user://puantaj_test/tok.csv"
	p.csv_kaydet(csv)
	var sat := FileAccess.get_file_as_string(csv).strip_edges().split("\n")
	var bas_son := PackedStringArray(Dil.t(Puantaj.CSV_BASLIK).split(";")).slice(-2)
	esit("csv başlık sonu Token;Önbellek token", sat[0].ends_with(";" + ";".join(bas_son)), true)
	esit("csv D1 satırı token sütunları", sat[1].ends_with(";165;1300"), true)
	esit("csv sütun sayısı başlık = satır", sat[1].split(";").size(), sat[0].split(";").size())
	p.kapat()
	# önbellekten yükleme + kaynak silinse de gün dosyası kalır
	_sil(K)
	var p2 := _yeni(K, V)
	p2.tara_senkron()
	esit("kaynak silindi: gün dosyasından token", [p2.token_gun(D1)["toplam"]["token"], p2.token_gun(D2)["toplam"]["token"]], [165, 35])
	# eski önbellek biçimi (tok alanı yok) yeniden okunur
	esit("SURUM 2", Puantaj.SURUM, 2)
	# Zincir.token_serit / brifing (saf)
	var kat := {"managers": [
		{"id": "a", "local_id": "la", "rutbe": "direktor", "state": "idle", "ad": "Direktör"},
		{"id": "b", "local_id": "lb", "rutbe": "serit", "serit": "Oynanış", "ata": ["la"], "state": "waiting", "ad": "O · Oynanış",
			"workers": [{"state": "done", "last_active": 100.0, "tur_say": 3}, {"state": "done", "last_active": 5.0, "tur_say": 2}]},
		{"id": "c", "local_id": "lc", "rutbe": "", "serit": "", "ata": ["la", "lb"], "state": "idle", "workers": [{"state": "working", "last_active": 150.0, "tur_say": 2}]},
		{"id": "d", "local_id": "ld", "rutbe": "", "serit": "", "ata": [], "state": "waiting", "title": "Tek başına"}]}
	var to := {"a": {"token": 100, "teslim": 0}, "b": {"token": 200, "teslim": 2}, "c": {"token": 100, "teslim": 1}, "d": {"token": 0}}
	var ts: Dictionary = Zincir.token_serit(kat, to)
	esit("token_serit anahtarlar", ts.keys(), ["direktor", "Oynanış", "diger"])
	esit("token_serit şerit = kendisi + alt halka", [ts["Oynanış"]["token"], ts["direktor"]["token"], ts["diger"]["token"]], [300, 100, 0])
	esit("token_serit pay", [snappedf(ts["Oynanış"]["pay"], 0.001), snappedf(ts["direktor"]["pay"], 0.001)], [0.75, 0.25])
	var br: Dictionary = Zincir.brifing(kat, to, 50.0, 200.0)
	esit("brifing şerit", br["Oynanış"], {"teslim": 3, "tur": 3, "token": 300, "bekleyen": ["O · Oynanış"]})
	esit("brifing diğer bekleyen başlıkla", br["diger"]["bekleyen"], ["Tek başına"])
	var ot: Dictionary = Puantaj.ornek_token_gun(6, "tr")["oturum"]
	esit("ornek_token_gun tr: m1 Fluff Frenzy, m5 yok", [ot.get("m1", {}).get("sirket", ""), ot.has("m5"), int(ot["m1"]["y"]["opus"][1]) > 0], ["Fluff Frenzy", false, true])
	esit("ornek_token_gun en: m5 Moonlight Games", Puantaj.ornek_token_gun(0, "en")["oturum"].get("m5", {}).get("sirket", ""), "Moonlight Games")
	_sil("user://puantaj_test")
