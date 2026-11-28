class_name Puantaj
extends RefCounted
## Mesai Defteri (v8 A1): transcript zaman damgalarından "sen kaç saat, ekip kaç saat" hesabı. SALT OKUR (kaynağa yazmaz).
## Kaynak: Claude transcript dosyaları + CokluOkuyucu sağlayıcı kayıtları (Codex/OpenCode/Antigravity).
## Satır başına JSON.parse YOK: satırlar bayt tamponundan kesilip dize aramasıyla okunur; yalnız kısa (<32 KB) başlık/plan satırları ayrıştırılır.
## Artımlı: dosya başına {boyut, ofset, kısmi durum} user://puantaj/dosyalar.json içinde; sonraki taramalar yalnız yeni baytları okur.
## Günlük özet: user://puantaj/YYYY-MM-DD.json (yalnız sayı + şirket/çalışan adı). Kaynak silinse de gün dosyası kalır.
## Ölçüler ve tanımlar: TASARIM_V6_MESAI_DEFTERI.md, TASARIM_V8_UYGULAMA.md (A1).

signal hazir                          ## ilk tarama bitti (ana iş parçacığında, isle() içinde yayımlanır)

const SURUM := 2                      ## v10.3: kayıtlara token defteri (tok) ve sağlayıcı kayıtları eklendi; eski önbellek yeniden okunur
const KISA_SATIR := 32768
const BLOK := 16 * 1024 * 1024
const KOVA := 96                      ## gün içi 15 dk'lık kova
const KOVA_SN := 900.0
const TEK_MESAJ_SN := 120.0           ## ardışık mesaj aralığı eşiği aşarsa eklenen süre
const TARAMA_ARALIK := 60.0
const BUYUK_OKUMA := 24 * 1024 * 1024 ## artımlı tarama bundan çoksa iş parçacığında yapılır
const UZUN_ARAC_SN := 3600.0          ## tool_use ile sonucu arasındaki boşluk en çok bu kadar sayılır
const KAYIT_ARALIK := 300.0           ## dosyalar.json en sık bu aralıkla yazılır
const GORUNEN_GOREV := ["task-notification", "peer", "coordinator"]

var kok: String
var veri_dizini := "user://puantaj"
var ayar_yolu := "user://ofis_ayarlar.json"
var esik_sn := 600.0                  ## mesajlar arası boşluk bundan kısaysa aktif sayılır (ayar: puantaj_esik_sn)
var gun_sonu_acik := true             ## ayar: gun_sonu_bildirim
var tz_sn := 0.0                      ## yerel saat farkı (sn); testler sabitler
var simdi_sn := -1.0                  ## test için sahte "şimdi" (unix); <0: gerçek saat # dil: yok (yorum)
var okuyucu: Okuyucu                  ## şirket çözümü için (sirketler / ad_haritasi testlerde ezilebilir)
var coklu_okuyucu: CokluOkuyucu = null ## uygulamada tüm sağlayıcıların Puantaj kayıtları

var ilerleme := 0.0                   ## ilk tarama ilerlemesi 0–1
var hazir_mi := false
var okunan_bayt := 0                  ## SON taramada okunan bayt (artımlı testi)
var son_tarama_ms := 0
var ilk_tarama_ms := 0
var tarama_sayisi := 0
var okunan_dosya := 0                 ## son taramada okunan dosya sayısı

var _dosyalar: Dictionary = {}        ## yol -> kayıt
var _gunler: Dictionary = {}          ## "YYYY-MM-DD" -> gün sözlüğü
var _bildirildi: Dictionary = {}
var _kilit := Mutex.new()
var _thread: Thread = null
var _son_tarama_t := -1.0
var _son_kayit_t := -1.0
var _yuklendi := false
var _tam_hesap := false
var _kirli := false
var _okuma_min := INF
var _is_toplam := 1
var _is_biten := 0
var _kapat := false


func _init(kok_yolu: String = "", dizin: String = "", ayar: String = "", coklu: CokluOkuyucu = null) -> void:
	coklu_okuyucu = coklu
	okuyucu = coklu.okuyucu if coklu != null else Okuyucu.new(kok_yolu)
	kok = okuyucu.kok
	if dizin != "":
		veri_dizini = dizin
	if ayar != "":
		ayar_yolu = ayar
	tz_sn = sistem_tz()
	OturumAdaptor.tz_sn = tz_sn
	ayarlari_yukle()


## Yerel saat − UTC (sn), yarım saate yuvarlı. Windows/Linux fark etmez.
static func sistem_tz() -> float:
	var yerel := float(Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system(false)))
	var utc := float(Time.get_unix_time_from_system())
	return roundf((yerel - utc) / 1800.0) * 1800.0


func ayarlari_yukle() -> void:
	if not FileAccess.file_exists(ayar_yolu):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(ayar_yolu))
	if d is Dictionary:
		if d.has("puantaj_esik_sn"):
			esik_sn = clampf(float(d["puantaj_esik_sn"]), 130.0, 3600.0)
		if d.has("gun_sonu_bildirim"):
			gun_sonu_acik = bool(d["gun_sonu_bildirim"])


# ---------------------------------------------------------------- zaman yardımcıları

func simdi() -> float:
	return simdi_sn if simdi_sn >= 0.0 else float(Time.get_unix_time_from_system())


func tarih_of(t: float) -> String:
	return Time.get_date_string_from_unix_time(int(floorf(t + tz_sn)))


func _gun_bas(t: float) -> float:
	return floorf((t + tz_sn) / 86400.0) * 86400.0 - tz_sn


func gun_epoch(tarih: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(tarih + "T00:00:00")) - tz_sn


func bugun_anahtar() -> String:
	return tarih_of(simdi())


func tarih_ekle(tarih: String, gun: int) -> String:
	return tarih_of(gun_epoch(tarih) + gun * 86400.0 + 43200.0)


func hafta_baslangici(tarih: String) -> String:
	var wd := int(Time.get_datetime_dict_from_unix_time(int(gun_epoch(tarih) + tz_sn + 43200.0))["weekday"])   # 0 = pazar
	return tarih_ekle(tarih, -((wd + 6) % 7))


# ---------------------------------------------------------------- önbellek (yükle / kaydet)

## JSON'dan gelen sayıları (float) gün sözlüğünde tamsayıya çevirir.
static func _normalle(g: Dictionary) -> Dictionary:
	for alan in ["sen_sn", "ekip_sn", "overtime_sn", "yokken_sn", "gece_sn", "mesaj", "gorev_toplam", "rekor_eszaman"]:
		g[alan] = int(g.get(alan, 0))
	if g.get("gorev") is Dictionary:
		for a in ["isci", "adim", "tur"]:
			g["gorev"][a] = int(g["gorev"].get(a, 0))
	for s in g.get("sirket_dagilim", {}):
		g["sirket_dagilim"][s]["ekip_sn"] = int(g["sirket_dagilim"][s]["ekip_sn"])
		g["sirket_dagilim"][s]["gorev"] = int(g["sirket_dagilim"][s]["gorev"])
	for ad in g.get("calisan", {}):
		var c: Dictionary = g["calisan"][ad]
		for a in ["sn", "gorev", "arac", "verilen_is", "adim"]:
			c[a] = int(c.get(a, 0))
		for a in c.get("araclar", {}):
			c["araclar"][a] = int(c["araclar"][a])
		for s in c.get("sirketler", {}):
			c["sirketler"][s] = int(c["sirketler"][s])
	return g


func _imza() -> String:
	var kaynak := ""
	if coklu_okuyucu != null:
		kaynak = str(JSON.stringify(AyarKaynak.sozluk("oturum_kaynaklari")).hash())
		kaynak += "|" + OS.get_environment("OFIS_SAGLAYICILAR")
	return okuyucu._esleme_imzasi() + "|g" + str(okuyucu.gizli_klasorler.hash()) + "|k" + str(kaynak.hash())


func yukle() -> void:
	_kilit.lock()
	_gunler.clear()
	_dosyalar.clear()
	_bildirildi.clear()
	DirAccess.make_dir_recursive_absolute(veri_dizini)
	var da := DirAccess.open(veri_dizini)
	if da != null:
		for f in da.get_files():
			if f.length() == 15 and f.ends_with(".json") and f[4] == "-" and f[7] == "-":
				var g = JSON.parse_string(FileAccess.get_file_as_string(veri_dizini + "/" + f))
				if g is Dictionary:
					_gunler[f.get_basename()] = _normalle(g)
	var b = JSON.parse_string(FileAccess.get_file_as_string(veri_dizini + "/bildirildi.json")) if FileAccess.file_exists(veri_dizini + "/bildirildi.json") else null
	if b is Dictionary:
		_bildirildi = b
	_tam_hesap = false
	var yol := veri_dizini + "/dosyalar.json"
	if FileAccess.file_exists(yol):
		var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
		if d is Dictionary and int(d.get("surum", 0)) == SURUM and float(d.get("tz", -1.0)) == tz_sn and String(d.get("imza", "")) == _imza() \
				and d.get("dosyalar") is Dictionary:
			_dosyalar = d["dosyalar"]
			_tam_hesap = float(d.get("esik", esik_sn)) != esik_sn
			for k in _dosyalar.keys():   # eski biçim kayıt (aktif süre öncesi): at, dosya yeniden okunsun
				var e = _dosyalar[k]
				if not (e is Dictionary) or not e.has("sg_bas") or not e.has("tur") or not e.has("tok"):
					_dosyalar.erase(k)
					_tam_hesap = true
	_yuklendi = true
	_kilit.unlock()


## dosyalar.json'u yazar (geçici dosya + yeniden adlandırma).
func kaydet() -> void:
	DirAccess.make_dir_recursive_absolute(veri_dizini)
	_kilit.lock()
	var govde := JSON.stringify({"surum": SURUM, "tz": tz_sn, "imza": _imza(), "esik": esik_sn, "dosyalar": _dosyalar})
	_kilit.unlock()
	var gecici := veri_dizini + "/dosyalar.json.tmp"
	var f := FileAccess.open(gecici, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(govde)
	f.close()
	var da := DirAccess.open(veri_dizini)
	if da != null:
		if da.file_exists("dosyalar.json"):
			da.remove("dosyalar.json")
		da.rename("dosyalar.json.tmp", "dosyalar.json")
	_kirli = false
	_son_kayit_t = Time.get_ticks_msec() / 1000.0


func _gun_yaz(tarih: String) -> void:
	var f := FileAccess.open(veri_dizini + "/" + tarih + ".json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_gunler[tarih]))
		f.close()


# ---------------------------------------------------------------- tarama denetimi

## İlk taramayı iş parçacığında başlatır (ana döngü donmaz). Bitince isle() `hazir` yayımlar.
func baslat() -> void:
	if not _yuklendi:
		yukle()
	_thread_baslat()


## v8 B: dosya okumadan bütün günleri kayıtlı dosya özetlerinden yeniden hesaplar (iş parçacığında). Isimler canlı katlara ad atadıktan sonra
## günlük kayıtlarda "<Şirket> müdürü" yer tutucusu kalmasın diye uygulama tarafından bir kez çağrılır. Tarama sürüyorsa false (sonra yeniden dene).
func yeniden_hesapla() -> bool:
	if _thread != null:
		return false
	if not _yuklendi:
		yukle()
	_tam_hesap = true
	_thread_baslat()
	return true


func _thread_baslat() -> void:
	if _thread != null:
		return
	var plan := _planla()
	_is_toplam = maxi(1, int(plan["toplam"]))
	_is_biten = 0
	_thread = Thread.new()
	_thread.start(_uygula.bind(plan["isler"]))


## Ana döngüden sık sık çağrılır (ucuz). 60 sn'de bir artımlı tarama; büyük okuma iş parçacığına gider. Yeni veri geldiyse true.
func isle() -> bool:
	if _thread != null:
		if _thread.is_alive():
			return false
		_thread.wait_to_finish()
		_thread = null
		_bitir_tarama()
		return true
	var t := Time.get_ticks_msec() / 1000.0
	if _son_tarama_t < 0.0:
		return false
	if t - _son_tarama_t < TARAMA_ARALIK:
		return false
	_son_tarama_t = t
	var plan := _planla()
	if coklu_okuyucu != null or int(plan["toplam"]) > BUYUK_OKUMA:
		_is_toplam = maxi(1, int(plan["toplam"]))
		_is_biten = 0
		_thread = Thread.new()
		_thread.start(_uygula.bind(plan["isler"]))
		return false
	_uygula(plan["isler"])
	_bitir_tarama()
	return true


func _bitir_tarama() -> void:
	_son_tarama_t = Time.get_ticks_msec() / 1000.0
	var ilk := not hazir_mi
	hazir_mi = true
	ilerleme = 1.0
	if ilk:
		ilk_tarama_ms = son_tarama_ms
		hazir.emit()


## Bloklayan tam tarama (testler, araçlar).
func tara_senkron() -> void:
	if not _yuklendi:
		yukle()
	var plan := _planla()
	_is_toplam = maxi(1, int(plan["toplam"]))
	_is_biten = 0
	_uygula(plan["isler"])
	_bitir_tarama()


## Uygulama kapanırken (uygulama._exit_tree): süren taramaya dur der, iş parçacığını bekler (v10.4 hata 3: çıkışta betik
## boşaltılırken iş parçacığı çalışıyordu -> "Nonexistent function" SCRIPT ERROR / ara sıra 0xC0000005). Yarım tur yazılmaz.
func kapat() -> void:
	_kapat = true
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _kirli:
		kaydet()


# ---------------------------------------------------------------- dosya listesi ve plan

## [{yol, tip ("m"|"i"), pdir, meta, ana}] — ana oturumlar + işçiler.
func _dosya_listesi() -> Array:
	var liste: Array = []
	var da := DirAccess.open(kok)
	if da == null:
		return liste
	for pdir in da.get_directories():
		var pyol := kok + "/" + pdir
		var pda := DirAccess.open(pyol)
		if pda == null:
			continue
		for f in pda.get_files():
			if f.ends_with(".jsonl"):
				liste.append({"yol": pyol + "/" + f, "tip": "m", "pdir": pdir, "meta": "", "ana": ""})
		for oturum in pda.get_directories():
			var sdir := pyol + "/" + oturum + "/subagents"
			var sda := DirAccess.open(sdir)
			if sda == null:
				continue
			for f2 in sda.get_files():
				if f2.begins_with("agent-") and f2.ends_with(".jsonl"):
					liste.append({"yol": sdir + "/" + f2, "tip": "i", "pdir": pdir, "meta": sdir + "/" + f2.trim_suffix(".jsonl") + ".meta.json",
						"ana": pyol + "/" + oturum + ".jsonl"})
	return liste


func _planla() -> Dictionary:
	var isler: Array = []
	var toplam := 0
	for d in _dosya_listesi():
		var eski: Dictionary = _dosyalar.get(d["yol"], {})
		var boyut := _boyut(String(d["yol"]))
		if boyut < 0:
			continue
		var sifirla := not eski.is_empty() and (boyut < int(eski["boyut"]) or float(eski.get("esik", esik_sn)) != esik_sn)
		var degisti := eski.is_empty() or boyut != int(eski["boyut"]) or sifirla
		if not degisti and d["tip"] == "i":
			degisti = float(FileAccess.get_modified_time(String(d["meta"]))) != float(eski.get("meta_mt", 0.0))
		if degisti:
			isler.append(d)
			toplam += maxi(0, boyut - (int(eski["ofset"]) if (not eski.is_empty() and not sifirla) else 0))
	return {"isler": isler, "toplam": toplam}


## Sağlayıcı kayıtları iş parçacığı içinde planlanır; SQLite taraması ana döngüyü bloklamaz.
func _saglayici_planla() -> Array:
	var isler: Array = []
	if coklu_okuyucu == null:
		return isler
	var mevcut := {}
	for item in coklu_okuyucu.puantaj_kayitlari(simdi()):
		var anahtar := String(item["anahtar"])
		var kayit: Dictionary = item["kayit"]
		mevcut[anahtar] = true
		var imza := OturumAdaptor.kayit_imza(kayit)
		var eski: Dictionary = _dosyalar.get(anahtar, {})
		if eski.is_empty() or int(eski.get("imza", 0)) != imza:
			isler.append({"tip": "saglayici", "anahtar": anahtar, "kayit": kayit})
	# Geçici tarama hatası "kayıt yok" demek değildir; hata varsa korunur.
	if coklu_okuyucu.hatalar.is_empty():
		for anahtar in _dosyalar.keys():
			if String(anahtar).begins_with("codex:") or String(anahtar).begins_with("opencode:") or String(anahtar).begins_with("antigravity:"):
				if not mevcut.has(String(anahtar)):
					_dosyalar.erase(anahtar)
					_tam_hesap = true
	return isler


## Değişen dosyaları okur, etkilenen günleri yeniden hesaplar, kaydeder. (İş parçacığında ya da ana iş parçacığında çalışır.)
func _uygula(isler: Array) -> void:
	var t0 := Time.get_ticks_msec()
	isler = _saglayici_planla() + isler
	_is_toplam = maxi(_is_toplam, isler.size())
	okunan_bayt = 0
	okunan_dosya = 0
	var kirli_ts := INF
	if _tam_hesap:
		kirli_ts = 0.0
	# v10.4 (hata 3): kayıtlar tur sonunda tek seferde işlenir; kapanışta (_kapat) yarım tur hiçbir şey yazmadan bırakılır
	# (yarım tur _dosyalar'a girseydi ofsetler ilerler ama günler yeniden hesaplanmaz -> eksik sayım kalıcı olurdu).
	var yeni_kayit := {}
	for d in isler:
		if _kapat:
			return
		if String(d.get("tip", "")) == "saglayici":
			var anahtar := String(d["anahtar"])
			var r: Dictionary = (d["kayit"] as Dictionary).duplicate(true)
			_saglayici_sirket(r, anahtar)
			r["imza"] = OturumAdaptor.kayit_imza(d["kayit"])
			if not r.has("tok"):
				r["tok"] = {}
			yeni_kayit[anahtar] = r
			kirli_ts = minf(kirli_ts, float(r.get("ts_min", simdi())))
			okunan_dosya += 1
			_is_biten += 1
			ilerleme = clampf(float(_is_biten) / float(_is_toplam), 0.0, 0.99)
			continue
		var yol := String(d["yol"])
		var sonuc := _dosya_isle(yol, String(d["tip"]), String(d["pdir"]), _dosyalar.get(yol, {}), String(d["meta"]), String(d["ana"]))
		if sonuc.is_empty():
			continue
		yeni_kayit[yol] = sonuc["kayit"]
		kirli_ts = minf(kirli_ts, float(sonuc["kirli"]))
		okunan_dosya += 1
	if _kapat:
		return
	_kilit.lock()
	for yol in yeni_kayit:
		_dosyalar[yol] = yeni_kayit[yol]
	_kilit.unlock()
	if kirli_ts < INF:
		var yeni := _hesapla(kirli_ts)
		_kilit.lock()
		for tarih in yeni:
			_gunler[tarih] = yeni[tarih]
		_kilit.unlock()
		DirAccess.make_dir_recursive_absolute(veri_dizini)
		for tarih in yeni:
			_gun_yaz(tarih)
		_kirli = true
		_tam_hesap = false
	var t := Time.get_ticks_msec() / 1000.0
	if _kirli and (_son_kayit_t < 0.0 or t - _son_kayit_t >= KAYIT_ARALIK or not hazir_mi):
		kaydet()
	tarama_sayisi += 1
	son_tarama_ms = Time.get_ticks_msec() - t0


# ---------------------------------------------------------------- dosya okuma (bayt tamponu, dize araması)

func _yeni_kayit(tip: String, pdir: String) -> Dictionary:
	return {"t": tip, "pdir": pdir, "boyut": 0, "ofset": 0, "ts_min": 0.0, "ts_son": 0.0, "sayac": {},
		"acik": -1.0, "sg_bas": -1.0, "sg_son": -1.0, "bek": false, "esik": esik_sn, "tur": [], "mesaj": [], "plan": [], "baslik": "", "son_istek": "", "ilk_istek": "", "guncel": "", "cwd": "", "sirket": "",
		"ana": "", "agent": "", "desc": "", "bitti": false, "meta_mt": 0.0, "tok": {}, "tok_rid": "", "own": ""}


func _dosya_isle(yol: String, tip: String, pdir: String, eski: Dictionary, meta_yol: String, ana: String) -> Dictionary:
	var boyut := _boyut(yol)
	if boyut < 0:
		return {}
	var r: Dictionary
	var kirli := INF
	var bas_ofset := 0
	if eski.is_empty():
		r = _yeni_kayit(tip, pdir)
	elif boyut < int(eski.get("boyut", 0)) or float(eski.get("esik", -1.0)) != esik_sn or not eski.has("sg_bas") or not eski.has("tur") or not eski.has("tok"):   # küçüldü, eşik değişti ya da eski biçim önbellek: sıfırdan oku
		r = _yeni_kayit(tip, pdir)
		if float(eski.get("ts_min", 0.0)) > 0.0:
			kirli = float(eski["ts_min"])
	else:
		r = eski.duplicate(true)
		bas_ofset = int(eski["ofset"])
		if float(r["sg_bas"]) >= 0.0:
			kirli = float(r["sg_bas"])
		elif float(r["ts_son"]) > 0.0:
			kirli = float(r["ts_son"])
	r["ana"] = ana
	r["own"] = (yol if tip == "m" else ana).get_file().get_basename()   # v10.3: kendi oturum kimliği (kopya satır eleme)
	_okuma_min = INF
	if boyut > bas_ofset:
		var f := FileAccess.open(yol, FileAccess.READ)
		if f == null:
			return {}
		f.seek(bas_ofset)
		var kalan := PackedByteArray()
		var pos := bas_ofset
		while pos < boyut:
			if _kapat:   # v10.4: kapanışta 16 MB'lık blok sınırında bırak
				f.close()
				return {}
			var buf := f.get_buffer(mini(BLOK, boyut - pos))
			if buf.size() == 0:
				break
			pos += buf.size()
			okunan_bayt += buf.size()
			_is_biten += buf.size()
			ilerleme = clampf(float(_is_biten) / float(_is_toplam), 0.0, 0.99)
			if kalan.size() > 0:
				buf = kalan + buf
			var s := 0
			while true:
				var e := buf.find(10, s)
				if e < 0:
					break
				if e - s > 24 and buf[s] == 123:
					var b2 := buf[s + 2]
					if b2 == 112:   # {"p...
						var satir := buf.slice(s, e).get_string_from_utf8()
						if satir.begins_with("{\"parentUuid\""):
							if tip == "m":
								_ana_satir(r, satir)
							else:
								_isci_satir(r, satir)
					elif tip == "m" and b2 == 116 and e - s < KISA_SATIR:   # {"t... (custom-title / agent-name / last-prompt)
						_baslik_satiri(r, buf.slice(s, e).get_string_from_utf8())
				s = e + 1
			kalan = buf.slice(s)
		f.close()
		r["ofset"] = pos - kalan.size()
	r["boyut"] = boyut
	kirli = minf(kirli, _okuma_min)
	if tip == "m":
		var onceki_sirket := String(r["sirket"])
		_sirket_ata(r, yol)
		if String(r["sirket"]) != onceki_sirket and float(r["ts_min"]) > 0.0:
			kirli = minf(kirli, float(r["ts_min"]))
	else:
		var mt := float(FileAccess.get_modified_time(meta_yol))
		if mt != float(r.get("meta_mt", 0.0)):
			var m = JSON.parse_string(FileAccess.get_file_as_string(meta_yol)) if FileAccess.file_exists(meta_yol) else null
			var bitti := false
			if m is Dictionary:
				bitti = m.get("finished", false) == true
				r["agent"] = String(m.get("agentType", ""))
				r["desc"] = String(m.get("description", ""))
			if bitti != bool(r["bitti"]) and float(r["ts_son"]) > 0.0:
				kirli = minf(kirli, float(r["ts_son"]))
			r["bitti"] = bitti
			r["meta_mt"] = mt
	return {"kayit": r, "kirli": kirli}


func _sirket_ata(r: Dictionary, yol: String) -> void:
	if String(r["sirket"]) != "":
		return   # eşleşen şirket kilitlenir: aynı oturum her zaman aynı şirkete düşer
	var baslik := String(r["baslik"])
	if baslik == "":
		baslik = okuyucu._baslik_dosyasi(yol.get_basename() + "/custom-title.json")
	# v9b: Okuyucu.sirket_icerik ile aynı sinyaller (elle eşleme, başlık, son istek, ilk istek); cwd her hesapta _sirket_coz'de çözülür
	r["sirket"] = okuyucu.sirket_icerik({"id": yol.get_file().get_basename(), "baslik": Yazi.duz(baslik), "son_istek": Yazi.duz(String(r["son_istek"])),
		"guncel_is": String(r.get("guncel", "")), "ilk_istek": String(r.get("ilk_istek", ""))})


func _saglayici_sirket(r: Dictionary, anahtar: String) -> void:
	if String(r.get("sirket", "")) != "":
		return
	var baslik := Yazi.duz(String(r.get("baslik", "")))
	r["sirket"] = okuyucu.sirket_icerik({"id": anahtar, "baslik": baslik, "son_istek": Yazi.duz(String(r.get("son_istek", ""))),
		"guncel_is": String(r.get("guncel", "")), "ilk_istek": String(r.get("ilk_istek", ""))})


func _baslik_satiri(r: Dictionary, s: String) -> void:
	if s.begins_with("{\"type\":\"custom-title\""):
		if String(r["baslik"]) == "":
			var d = JSON.parse_string(s)
			if d is Dictionary:
				r["baslik"] = String(d.get("customTitle", ""))
	elif s.begins_with("{\"type\":\"agent-name\""):
		if String(r["baslik"]) == "":
			var d2 = JSON.parse_string(s)
			if d2 is Dictionary:
				r["baslik"] = String(d2.get("agentName", ""))
	elif s.begins_with("{\"type\":\"last-prompt\""):
		if String(r["son_istek"]) == "":
			var d3 = JSON.parse_string(s)
			if d3 is Dictionary:
				r["son_istek"] = String(d3.get("lastPrompt", ""))


## En sondaki üst düzey zaman damgası ("uuid":"…","timestamp":"…"). İç içe nesnelerdeki "timestamp"lara kanmaz.
static func ts_bul(s: String) -> float:
	var i := s.rfind("\",\"timestamp\":\"")
	var deneme := 0
	while i >= 44 and deneme < 8:
		if s.substr(i - 44, 8) == "\"uuid\":\"":
			return Okuyucu.iso_sn(s.substr(i + 15, 24))
		i = s.rfind("\",\"timestamp\":\"", i - 1)
		deneme += 1
	i = s.rfind("\"timestamp\":\"")
	if i >= 0:
		return Okuyucu.iso_sn(s.substr(i + 13, 24))
	return 0.0


static func origin_kind(s: String) -> String:
	var i := s.find("\"origin\":{\"kind\":\"")
	if i < 0:
		return ""
	var j := s.find("\"", i + 18)
	return s.substr(i + 18, j - i - 18) if j > 0 else ""


## İçeriğin ilk ~40 karakteri (string içerik ya da ilk text bloğu).
static func metin_basi(bas: String) -> String:
	var i := bas.find("\"content\":\"")
	if i >= 0:
		return bas.substr(i + 11, 40)
	i = bas.find("\"text\":\"")
	if i >= 0:
		return bas.substr(i + 8, 40)
	return ""


## Ham satırdan JSON dize alanı ("recap":"...") başı (≤n karakter, kaçışlar kabaca çözülür); yoksa "".
static func _alan_metni(s: String, alan: String, n: int) -> String:
	var anahtar := "\"" + alan + "\":\""
	var i := s.find(anahtar)
	if i < 0:
		return ""
	return s.substr(i + anahtar.length(), n + 20).replace("\\n", " ").replace("\\\"", "\"").replace("\\\\", "\\").substr(0, n)


## İlk insan isteğinin başı (≤400 karakter, ham satırdan; kaçışlar kabaca çözülür). Yalnız şirket sinyali olarak kullanılır.
static func _ilk_metin(s: String) -> String:
	var i := s.find("\"content\":\"")
	var uz := 11
	if i < 0:
		i = s.find("\"text\":\"")
		uz = 8
	if i < 0 or i > 1500:
		return ""
	var t := s.substr(i + uz, 520).replace("\\n", " ").replace("\\\"", "\"").replace("\\\\", "\\")
	return Okuyucu._kisalt(Yazi.duz(t), 400)


## "insan" | "gorev" | "kes" (kullanıcı kesintisi) | "yok"
static func kullanici_sinifi(kind: String, meta: bool, metin: String) -> String:
	if kind == "human":
		return "insan"
	if kind in GORUNEN_GOREV:
		return "gorev"
	if kind != "":
		return "yok"
	if metin.begins_with("<task-notification>") or metin.begins_with("Another Claude session"):
		return "gorev"
	if metin.begins_with("[Request interrupted"):
		return "kes"
	if meta:
		return "yok"
	for on in ["<command-", "<local-command", "<system-reminder>", "[Image:", "This session is being continued", "Caveat:"]:
		if metin.begins_with(on):
			return "yok"
	return "insan"


func _sayac(r: Dictionary, ts: float) -> Dictionary:
	var d := tarih_of(ts)
	var sy: Dictionary = r["sayac"]
	if not sy.has(d):
		sy[d] = {"arac": 0, "araclar": {}, "adim": 0, "tur": 0}
	return sy[d]


func _zaman_isle(r: Dictionary, ts: float) -> void:
	if ts > float(r["ts_son"]):
		r["ts_son"] = ts
	if float(r["ts_min"]) <= 0.0 or ts < float(r["ts_min"]):
		r["ts_min"] = ts
	_okuma_min = minf(_okuma_min, ts)


## Aktif süre parçaları: ardışık iki zaman damgası arası eşikten (esik) kısaysa olduğu gibi eklenir, uzunsa 0 eklenir.
## Bekleyen uzun araç (tool_use -> tool_result) boşluğu en çok UZUN_ARAC_SN sayılır.
func _seg_basla(r: Dictionary, ts: float) -> void:
	r["sg_bas"] = ts
	r["sg_son"] = ts
	r["bek"] = false


func _seg_kapat(r: Dictionary) -> void:
	if float(r["sg_bas"]) >= 0.0 and float(r["sg_son"]) > float(r["sg_bas"]):
		(r["tur"] as Array).append([float(r["sg_bas"]), float(r["sg_son"])])
	r["sg_bas"] = -1.0
	r["sg_son"] = -1.0


func _seg_uzat(r: Dictionary, ts: float) -> void:
	if float(r["sg_bas"]) < 0.0:
		_seg_basla(r, ts)
		return
	var son := float(r["sg_son"])
	if ts <= son:
		return
	var uzun := bool(r["bek"])
	var lim := UZUN_ARAC_SN if uzun else float(r["esik"])
	if ts - son < lim:
		r["sg_son"] = ts
	else:
		if uzun:
			r["sg_son"] = son + UZUN_ARAC_SN
		_seg_kapat(r)
		_seg_basla(r, ts)


func _ana_satir(r: Dictionary, s: String) -> void:
	var ts := ts_bul(s)
	if ts <= 0.0:
		return
	var bas := s.substr(0, 700)
	if String(r["cwd"]) == "":
		var ci := s.rfind(",\"cwd\":\"")
		if ci >= 0:
			var cj := s.find("\",", ci + 8)
			if cj > 0:
				r["cwd"] = s.substr(ci + 8, cj - ci - 8).replace("\\\\", "/")
	if bas.find("\"attachment\":{\"type\":\"") >= 0:
		if bas.find("\"attachment\":{\"type\":\"queued_command\"") >= 0:
			var kind_a := origin_kind(s)
			if kind_a == "human" or kind_a in GORUNEN_GOREV:
				if kind_a == "human":
					(r["mesaj"] as Array).append(ts)
				if float(r["acik"]) < 0.0:
					r["acik"] = ts
					_seg_basla(r, ts)
				_zaman_isle(r, ts)
		return
	if bas.find("\"type\":\"user\"") >= 0:
		if bas.find("\"type\":\"tool_result\"") >= 0:
			if float(r["acik"]) >= 0.0:
				_seg_uzat(r, ts)
			r["bek"] = false
			_zaman_isle(r, ts)
			return
		var sinif := kullanici_sinifi(origin_kind(s), s.find("\"isMeta\":true") >= 0, metin_basi(bas))
		match sinif:
			"insan":
				if String(r.get("ilk_istek", "")) == "":
					r["ilk_istek"] = _ilk_metin(s)
				r["guncel"] = ""   # Okuyucu: soru/recap yalnız son insan isteğinden sonra geçerli
				(r["mesaj"] as Array).append(ts)
				if float(r["acik"]) >= 0.0:
					_seg_kapat(r)   # tur bitmeden yeni mesaj: önceki tur son satırda kesilir
				r["acik"] = ts
				_seg_basla(r, ts)
			"gorev":
				if float(r["acik"]) < 0.0:
					r["acik"] = ts
					_seg_basla(r, ts)
				else:
					_seg_uzat(r, ts)
			"kes":
				if float(r["acik"]) >= 0.0:
					_seg_uzat(r, ts)
					_seg_kapat(r)
					r["acik"] = -1.0
			_:
				if float(r["acik"]) >= 0.0:
					_seg_uzat(r, ts)
		_zaman_isle(r, ts)
	elif bas.find("\"role\":\"assistant\"") >= 0:
		if s.find("__wrap_up\"") >= 0:   # v9b: Okuyucu'nun guncel_is'ine yakın şirket sinyali (soru + recap)
			r["guncel"] = Yazi.duz(_alan_metni(s, "ask", 200) + " " + _alan_metni(s, "recap", 300))
		var bitis := s.find("\"stop_reason\":\"end_turn\"") >= 0
		var arac_var := _arac_say(r, s, ts)
		_token_isle(r, s, ts, bas)
		if float(r["acik"]) < 0.0:
			if not bitis:
				r["acik"] = ts
				_seg_basla(r, ts)
		else:
			_seg_uzat(r, ts)
		if arac_var and float(r["acik"]) >= 0.0:
			r["bek"] = true
		_zaman_isle(r, ts)
		if bitis and float(r["acik"]) >= 0.0:
			_seg_kapat(r)
			r["acik"] = -1.0
			_sayac(r, ts)["tur"] += 1


func _isci_satir(r: Dictionary, s: String) -> void:
	var ts := ts_bul(s)
	if ts <= 0.0:
		return
	var bas := s.substr(0, 700)
	if bas.find("\"type\":\"user\"") >= 0:
		_seg_uzat(r, ts)
		r["bek"] = false
		_zaman_isle(r, ts)
	elif bas.find("\"role\":\"assistant\"") >= 0:
		var arac_var := _arac_say(r, s, ts)
		_token_isle(r, s, ts, bas)
		_seg_uzat(r, ts)
		if arac_var:
			r["bek"] = true
		_zaman_isle(r, ts)


## v10.3 token defteri: asistan satırının message.usage'ı -> r["tok"][gün][model] = [in, cc, cr, out, istek]. JSON.parse YOK (dize araması).
## Tekilleştirme (VERI_SOZLESMESI v10.3): (1) aynı istek (requestId, yoksa message.id) art arda satırlara bölünür -> yalnız ilk satır;
## (2) fork/devir kopyası: satırın sessionId'si dosyanın kendi oturumu (r["own"]) değilse başka dosyanın satırıdır -> atlanır.
## Dört alan da 0 ya da model "<synthetic>" -> atlanır.
func _token_isle(r: Dictionary, s: String, ts: float, bas: String) -> void:
	const U := "\"usage\":{\"input_tokens\":"
	var ui := s.rfind(U)
	if ui < 0:
		return
	var own := String(r.get("own", ""))
	if own != "":
		var si := s.rfind("\"sessionId\":\"")
		if si >= 0 and (s.substr(si + 13, own.length()) != own or s.unicode_at(si + 13 + own.length()) != 34):
			return
	var rid := ""
	var ri := s.rfind("\"requestId\":\"")
	if ri >= 0:
		var rj := s.find("\"", ri + 13)
		rid = s.substr(ri + 13, rj - ri - 13) if rj > 0 else ""
	if rid == "":
		var mi := bas.find("\"id\":\"msg_")
		if mi >= 0:
			var mj := bas.find("\"", mi + 6)
			rid = bas.substr(mi + 6, mj - mi - 6) if mj > 0 else ""
	if rid != "" and rid == String(r.get("tok_rid", "")):
		return
	var model := ""
	var mo := bas.find("\"model\":\"")
	if mo >= 0:
		var mq := bas.find("\"", mo + 9)
		if mq > 0:
			model = bas.substr(mo + 9, mq - mo - 9)
	if model == "<synthetic>":
		return
	var v_in := _usage_sayi(s, ui + U.length())
	var v_cc := _usage_sayi_ad(s, "\"cache_creation_input_tokens\":", ui)
	var v_cr := _usage_sayi_ad(s, "\"cache_read_input_tokens\":", ui)
	var v_out := _usage_sayi_ad(s, "\"output_tokens\":", ui)
	if v_in + v_cc + v_cr + v_out == 0:
		return
	r["tok_rid"] = rid
	var mk := Okuyucu.model_kisa(model)
	if mk == "":
		mk = "diger"
	var tarih := tarih_of(ts)
	var tk: Dictionary = r["tok"]
	if not tk.has(tarih):
		tk[tarih] = {}
	var gm: Dictionary = tk[tarih]
	if not gm.has(mk):
		gm[mk] = [0, 0, 0, 0, 0]
	var a: Array = gm[mk]
	a[0] = int(a[0]) + v_in
	a[1] = int(a[1]) + v_cc
	a[2] = int(a[2]) + v_cr
	a[3] = int(a[3]) + v_out
	a[4] = int(a[4]) + 1


## s[i]'den başlayan tamsayı (rakam olmayan ilk karakterde biter).
static func _usage_sayi(s: String, i: int) -> int:
	var j := i
	var n := s.length()
	while j < n and j - i < 15:
		var c := s.unicode_at(j)
		if c < 48 or c > 57:
			break
		j += 1
	return s.substr(i, j - i).to_int() if j > i else 0


## usage nesnesi içinde (ui'den sonraki ilk 400 karakter) anahtarın sayısı; yoksa 0.
static func _usage_sayi_ad(s: String, anahtar: String, ui: int) -> int:
	var i := s.find(anahtar, ui)
	if i < 0 or i - ui > 400:
		return 0
	return _usage_sayi(s, i + anahtar.length())


## Kaydın aktif süresi (sn): kapalı parçalar + açık parça.
static func aktif_sn(r: Dictionary) -> float:
	var t := 0.0
	for a in r["tur"]:
		t += float(a[1]) - float(a[0])
	if float(r["sg_bas"]) >= 0.0:
		t += maxf(0.0, float(r["sg_son"]) - float(r["sg_bas"]))
	return t


## Satırdaki tool_use çağrılarını sayar (update_plan / wrap_up araç sayılmaz, plan adımı sayılır). Satırda tool_use varsa true.
func _arac_say(r: Dictionary, s: String, ts: float) -> bool:
	const ISARET := "\"type\":\"tool_use\",\"id\":\""
	var i := s.find(ISARET)
	var plan_var := false
	var arac_var := i >= 0
	while i >= 0:
		var j := s.find("\"name\":\"", i)
		if j < 0:
			break
		var k := s.find("\"", j + 8)
		if k < 0:
			break
		if j - i < 120:
			var ad := s.substr(j + 8, k - j - 8)
			if ad.ends_with("__update_plan") or ad.ends_with("__wrap_up"):
				plan_var = true
			else:
				var c := _sayac(r, ts)
				c["arac"] += 1
				var al: Dictionary = c["araclar"]
				al[ad] = int(al.get(ad, 0)) + 1
		i = s.find(ISARET, k)
	if plan_var and String(r["t"]) == "m" and s.length() < KISA_SATIR:
		_plan_isle(r, s, ts)
	return arac_var


func _plan_isle(r: Dictionary, s: String, ts: float) -> void:
	var d = JSON.parse_string(s)
	if not (d is Dictionary) or not (d.get("message") is Dictionary):
		return
	var icerik = d["message"].get("content", [])
	if not (icerik is Array):
		return
	for p in icerik:
		if not (p is Dictionary) or String(p.get("type", "")) != "tool_use":
			continue
		var ad := String(p.get("name", ""))
		if not (ad.ends_with("__update_plan") or ad.ends_with("__wrap_up")):
			continue
		var onceki := {}
		for it in r["plan"]:
			if String(it["status"]) == "completed":
				onceki[String(it["content"])] = true
		var plan: Array = Okuyucu._plan_uygula(r["plan"], ad, p.get("input", {}), {})
		r["plan"] = plan
		var yeni := 0
		for it in plan:
			if String(it["status"]) == "completed" and not onceki.has(String(it["content"])):
				yeni += 1
		if yeni > 0:
			_sayac(r, ts)["adim"] += yeni


# ---------------------------------------------------------------- şirket / ad çözümü

## Ana oturum kaydı -> şirket (Okuyucu.katlari_kur mantığı: eşleşme yoksa cwd kat adı; alt klasör üst projeye katılır).
func _sirket_coz() -> Dictionary:
	var projeler := {}
	var yollar: Array = []
	for yol in _dosyalar:
		var r: Dictionary = _dosyalar[yol]
		if r["t"] != "m":
			continue
		var p := okuyucu._proje_yolu(String(r.get("cwd", "")), String(r["pdir"]))
		projeler[yol] = p
		if not (p in yollar):
			yollar.append(p)
	yollar.sort_custom(func(a, b): return String(a).length() < String(b).length())
	var genis_kokler := [PlatformYol.ev().replace("\\", "/").trim_suffix("/").to_lower(), "/", "/tmp", "/private/tmp"]
	var sonuc := {}
	for yol in projeler:
		var p: String = projeler[yol]
		for ust in yollar:
			var ust_metin := String(ust).replace("\\", "/").trim_suffix("/")
			if ust_metin.to_lower() in genis_kokler or (ust_metin.length() == 2 and ust_metin[1] == ":"):
				continue
			if ust != p and p.to_lower().begins_with(ust_metin.to_lower() + "/"):
				p = ust
				break
		var s := String(_dosyalar[yol]["sirket"])
		sonuc[yol] = Okuyucu.GIZLI_AD if okuyucu.gizli_mi(p) else (s if s != "" else okuyucu._kat_adi(p))
	return sonuc


## Müdür adı: YAZMAYAN sorgu (Isimler.mudur_temel havuzdan kalıcı atama yapıp ayar dosyasına yazar, burada kullanılmaz).
## Kayıtlı ad varsa o; yoksa "<Şirket> müdürü". Bu ad hiçbir yere kaydedilmez.
static func mudur_adi_oku(sirket: String) -> String:
	var h: Dictionary = Isimler.harita if not Isimler.harita.is_empty() else Isimler.VARSAYILAN
	var ad := Isimler._bul(h["mudur"], sirket)
	if ad != "":
		return ad
	if Isimler.havuz_atama.has(sirket):
		return String(Isimler.havuz_atama[sirket])
	return sirket + " müdürü"   # dil: yok (günlük kayıtta saklanan yer tutucu; çevrilmez)


func _mudur_adi(sirket: String, onbellek: Dictionary) -> String:
	if not onbellek.has(sirket):
		onbellek[sirket] = mudur_adi_oku(sirket)
	return String(onbellek[sirket])


# ---------------------------------------------------------------- hesap

func _gun_iskelet(tarih: String) -> Dictionary:
	var egri: Array = []
	egri.resize(KOVA)
	egri.fill(0.0)
	return {"tarih": tarih, "sen_sn": 0, "ekip_sn": 0, "overtime_sn": 0, "yokken_sn": 0, "gece_sn": 0, "mesaj": 0,
		"gorev": {"isci": 0, "adim": 0, "tur": 0}, "gorev_toplam": 0, "sirket_dagilim": {}, "calisan": {},
		"yogunluk_egri": egri, "rekor_eszaman": 0, "en_yogun_saat": "", "token": {"oturum": {}}}


## [b, e] ile ayrık sıralı aralıklar (baslar/bitisler) arasındaki kesişim süresi.
static func _kesisim(b: float, e: float, baslar: PackedFloat64Array, bitisler: PackedFloat64Array) -> float:
	var lo := 0
	var hi := baslar.size()
	while lo < hi:   # bitişi b'den büyük ilk aralık
		var mid := (lo + hi) >> 1
		if bitisler[mid] > b:
			hi = mid
		else:
			lo = mid + 1
	var toplam := 0.0
	var i := lo
	while i < baslar.size() and baslar[i] < e:
		toplam += minf(e, bitisler[i]) - maxf(b, baslar[i])
		i += 1
	return toplam


func _sirket_kaydi(g: Dictionary, s: String) -> Dictionary:
	var sd: Dictionary = g["sirket_dagilim"]
	if not sd.has(s):
		sd[s] = {"ekip_sn": 0.0, "gorev": 0}
	return sd[s]


func _calisan_kaydi(g: Dictionary, ad: String, tur: String) -> Dictionary:
	var c: Dictionary = g["calisan"]
	if not c.has(ad):
		c[ad] = {"tur": tur, "sn": 0.0, "gorev": 0, "arac": 0, "araclar": {}, "sirketler": {}, "verilen_is": 0, "adim": 0}
	return c[ad]


## kirli_ts'den itibaren günleri yeniden hesaplar (önceki günlere dokunmaz). Dönen: {tarih: gün}.
func _hesapla(kirli_ts: float) -> Dictionary:
	var gun0 := _gun_bas(kirli_ts) if kirli_ts > 0.0 else -1.0e12
	var tarih0 := tarih_of(kirli_ts) if kirli_ts > 0.0 else "0000-00-00"
	var sc := _sirket_coz()
	var mudur_onbellek := {}
	var iv: Array = []            # [bas, bit, sirket, ad, tur]
	var gorulen := {}
	var mesajlar: Array = []
	for yol in _dosyalar:
		var r: Dictionary = _dosyalar[yol]
		if r["t"] == "m":
			mesajlar.append_array(r["mesaj"])
			if float(r["ts_son"]) < gun0:
				continue
			var s: String = sc[yol]
			var ad := _mudur_adi(s, mudur_onbellek)
			for a in r["tur"]:
				if float(a[1]) <= gun0:
					continue
				var anahtar := "%.3f|%.3f|%s|%s|%s" % [a[0], a[1], s, ad, "m"]
				if gorulen.has(anahtar):
					continue   # çatallanmış/sürdürülmüş oturum kopyası
				gorulen[anahtar] = true
				iv.append([float(a[0]), float(a[1]), s, ad, "m"])
			if float(r["sg_bas"]) >= 0.0 and float(r["sg_son"]) > float(r["sg_bas"]):
				iv.append([float(r["sg_bas"]), float(r["sg_son"]), s, ad, "m"])
		else:
			if float(r["ts_son"]) <= gun0:
				continue
			var s2 := _isci_sirketi(r, sc)
			var adw := Isimler.isci_ad(String(r["agent"]))
			for a in r["tur"]:
				if float(a[1]) > gun0:
					iv.append([float(a[0]), float(a[1]), s2, adw, "i"])
			if float(r["sg_bas"]) >= 0.0 and float(r["sg_son"]) > float(r["sg_bas"]):
				iv.append([float(r["sg_bas"]), float(r["sg_son"]), s2, adw, "i"])
	# sen aralıkları
	mesajlar.sort()
	var benzersiz: Array = []
	for t in mesajlar:
		if benzersiz.is_empty() or float(t) != float(benzersiz[benzersiz.size() - 1]):
			benzersiz.append(float(t))
	var sen: Array = []
	for i in benzersiz.size():
		var e := float(benzersiz[i]) + TEK_MESAJ_SN
		if i + 1 < benzersiz.size() and float(benzersiz[i + 1]) - float(benzersiz[i]) < esik_sn:
			e = float(benzersiz[i + 1])
		if not sen.is_empty() and float(sen[sen.size() - 1][1]) >= float(benzersiz[i]):
			sen[sen.size() - 1][1] = maxf(float(sen[sen.size() - 1][1]), e)
		else:
			sen.append([float(benzersiz[i]), e])
	var sb := PackedFloat64Array()
	var se := PackedFloat64Array()
	for a in sen:
		sb.append(float(a[0]))
		se.append(float(a[1]))
	var gunler := {}
	var olaylar := {}   # tarih -> PackedInt64Array (rekor süpürmesi)
	for a in sen:
		var b := maxf(float(a[0]), gun0)
		var e := float(a[1])
		if e <= b:
			continue
		var d := _gun_bas(b)
		while d < e:
			var tarih := tarih_of(d + 1.0)
			if not gunler.has(tarih):
				gunler[tarih] = _gun_iskelet(tarih)
			gunler[tarih]["sen_sn"] += minf(e, d + 86400.0) - maxf(b, d)
			d += 86400.0
	for t in benzersiz:
		if float(t) >= gun0:
			var tarih2 := tarih_of(float(t))
			if not gunler.has(tarih2):
				gunler[tarih2] = _gun_iskelet(tarih2)
			gunler[tarih2]["mesaj"] += 1
	# ekip aralıkları
	for it in iv:
		var b := maxf(float(it[0]), gun0)
		var e := float(it[1])
		if e <= b:
			continue
		var s: String = it[2]
		var ad: String = it[3]
		var d := _gun_bas(b)
		while d < e:
			var tarih := tarih_of(d + 1.0)
			if not gunler.has(tarih):
				gunler[tarih] = _gun_iskelet(tarih)
			var g: Dictionary = gunler[tarih]
			var x := maxf(b, d)
			var y := minf(e, d + 86400.0)
			var sure := y - x
			g["ekip_sn"] += sure
			g["yokken_sn"] += sure - _kesisim(x, y, sb, se)
			g["gece_sn"] += maxf(0.0, minf(y, d + GECE_BIT_SN) - x) + maxf(0.0, y - maxf(x, d + GECE_BAS_SN))
			_sirket_kaydi(g, s)["ekip_sn"] += sure
			var c := _calisan_kaydi(g, ad, "mudur" if it[4] == "m" else "isci")
			c["sn"] += sure
			var sk: Dictionary = c["sirketler"]
			sk[s] = float(sk.get(s, 0.0)) + sure
			var egri: Array = g["yogunluk_egri"]
			var k0 := clampi(int((x - d) / KOVA_SN), 0, KOVA - 1)
			var k1 := clampi(int((y - d - 0.0001) / KOVA_SN), 0, KOVA - 1)
			for k in range(k0, k1 + 1):
				var kb := d + k * KOVA_SN
				egri[k] = float(egri[k]) + (minf(y, kb + KOVA_SN) - maxf(x, kb)) / KOVA_SN
			if not olaylar.has(tarih):
				olaylar[tarih] = PackedInt64Array()
			var oa: PackedInt64Array = olaylar[tarih]
			oa.append(int(roundf(x * 1000.0)) * 2 + 1)
			oa.append(int(roundf(y * 1000.0)) * 2)
			olaylar[tarih] = oa
			d += 86400.0
	# sayaçlar (araç, plan adımı, kapanan tur, biten işçi, verilen iş)
	for yol in _dosyalar:
		var r: Dictionary = _dosyalar[yol]
		if float(r["ts_son"]) < gun0:
			continue
		if r["t"] == "m":
			var s: String = sc[yol]
			var ad := _mudur_adi(s, mudur_onbellek)
			for tarih in r["sayac"]:
				if String(tarih) < tarih0:
					continue
				var c: Dictionary = r["sayac"][tarih]
				if not gunler.has(tarih):
					gunler[tarih] = _gun_iskelet(tarih)
				var g: Dictionary = gunler[tarih]
				g["gorev"]["tur"] += int(c["tur"])
				g["gorev"]["adim"] += int(c["adim"])
				_sirket_kaydi(g, s)["gorev"] += int(c["adim"])
				var cal := _calisan_kaydi(g, ad, "mudur")
				cal["adim"] += int(c["adim"])
				cal["gorev"] += int(c["adim"])
				_arac_ekle(cal, c)
			var mid := String(yol).get_file().get_basename()
			for tarih in r.get("tok", {}):
				if String(tarih) < tarih0:
					continue
				if not gunler.has(tarih):
					gunler[tarih] = _gun_iskelet(tarih)
				_tok_ekle(gunler[tarih], mid, s, "y", r["tok"][tarih])
		else:
			var s2 := _isci_sirketi(r, sc)
			var ad2 := Isimler.isci_ad(String(r["agent"]))
			var ana: Dictionary = _dosyalar.get(String(r["ana"]), {})
			for tarih in r["sayac"]:
				if String(tarih) < tarih0:
					continue
				if not gunler.has(tarih):
					gunler[tarih] = _gun_iskelet(tarih)
				_arac_ekle(_calisan_kaydi(gunler[tarih], ad2, "isci"), r["sayac"][tarih])
			var mid2 := String(r["ana"]).get_file().get_basename()
			for tarih in r.get("tok", {}):
				if String(tarih) < tarih0:
					continue
				if not gunler.has(tarih):
					gunler[tarih] = _gun_iskelet(tarih)
				_tok_ekle(gunler[tarih], mid2, s2, "i", r["tok"][tarih])
			if bool(r["bitti"]) and float(r["ts_son"]) > 0.0:
				var tb := tarih_of(float(r["ts_son"]))
				if tb >= tarih0:
					if not gunler.has(tb):
						gunler[tb] = _gun_iskelet(tb)
					var gb: Dictionary = gunler[tb]
					gb["gorev"]["isci"] += 1
					_sirket_kaydi(gb, s2)["gorev"] += 1
					_calisan_kaydi(gb, ad2, "isci")["gorev"] += 1
					_tok_ekle(gb, mid2, s2, "i", {})   # v10.3 E5: müdür başına teslim (biten işçi) sayısı
					gb["token"]["oturum"][mid2]["teslim"] = int(gb["token"]["oturum"][mid2].get("teslim", 0)) + 1
			if float(r["ts_min"]) > 0.0:
				var tv := tarih_of(float(r["ts_min"]))
				if tv >= tarih0:
					if not gunler.has(tv):
						gunler[tv] = _gun_iskelet(tv)
					_calisan_kaydi(gunler[tv], _mudur_adi(s2, mudur_onbellek), "mudur")["verilen_is"] += 1
	# sonlandır: tamsayıya yuvarla, rekor ve en yoğun saat
	for tarih in gunler:
		var g: Dictionary = gunler[tarih]
		for alan in ["sen_sn", "ekip_sn", "yokken_sn", "gece_sn"]:
			g[alan] = int(roundf(float(g[alan])))
		g["overtime_sn"] = maxi(0, int(g["ekip_sn"]) - int(g["sen_sn"]))
		g["gorev_toplam"] = int(g["gorev"]["isci"]) + int(g["gorev"]["adim"])
		for s in g["sirket_dagilim"]:
			g["sirket_dagilim"][s]["ekip_sn"] = int(roundf(float(g["sirket_dagilim"][s]["ekip_sn"])))
		for ad in g["calisan"]:
			var c: Dictionary = g["calisan"][ad]
			c["sn"] = int(roundf(float(c["sn"])))
			for s in c["sirketler"]:
				c["sirketler"][s] = int(roundf(float(c["sirketler"][s])))
		var egri: Array = g["yogunluk_egri"]
		for k in KOVA:
			egri[k] = snappedf(float(egri[k]), 0.001)
		g["en_yogun_saat"] = en_yogun_saat(egri)
		var oa2: PackedInt64Array = olaylar.get(tarih, PackedInt64Array())
		oa2.sort()
		var simdiki := 0
		var en := 0
		for ev in oa2:
			simdiki += 1 if (ev & 1) == 1 else -1
			en = maxi(en, simdiki)
		g["rekor_eszaman"] = en
	return gunler


const GECE_BAS_SN := 22.0 * 3600.0
const GECE_BIT_SN := 8.0 * 3600.0


func _isci_sirketi(r: Dictionary, sc: Dictionary) -> String:
	if sc.has(String(r["ana"])):
		return String(sc[String(r["ana"])])
	var yedek := okuyucu._proje_yolu("", String(r["pdir"]))
	return Okuyucu.GIZLI_AD if okuyucu.gizli_mi(yedek) else okuyucu._kat_adi(yedek)


## v10.3: gün kaydına bir dosyanın o günkü token birikimini ekler. g.token.oturum[mid] = {sirket, y:{model:[in,cc,cr,out,istek]}, i:{...}}
## (y = müdürün kendi istekleri, i = o müdürün işçileri).
static func _tok_ekle(g: Dictionary, mid: String, sirket: String, kol: String, gm: Dictionary) -> void:
	if not g.has("token"):
		g["token"] = {"oturum": {}}
	var ot: Dictionary = g["token"]["oturum"]
	if not ot.has(mid):
		ot[mid] = {"sirket": sirket, "y": {}, "i": {}}
	var hedef: Dictionary = ot[mid][kol]
	for mk in gm:
		var a: Array = gm[mk]
		if not hedef.has(mk):
			hedef[mk] = [0, 0, 0, 0, 0]
		var h: Array = hedef[mk]
		for k in 5:
			h[k] = int(h[k]) + int(a[k])


static func _arac_ekle(cal: Dictionary, c: Dictionary) -> void:
	cal["arac"] += int(c["arac"])
	var al: Dictionary = cal["araclar"]
	for a in c["araclar"]:
		al[a] = int(al.get(a, 0)) + int(c["araclar"][a])


## 15 dk'lık 96 değerden saat başı hizalı en yoğun pencere ("02:00–03:00"); veri yoksa "".
static func en_yogun_saat(egri: Array) -> String:
	var en := 0.0
	var h_en := -1
	for h in 24:
		var t := 0.0
		for k in 4:
			t += float(egri[h * 4 + k])
		if t > en + 0.0001:
			en = t
			h_en = h
	if h_en < 0:
		return ""
	return "%02d:00–%02d:00" % [h_en, (h_en + 1) % 24]


# ---------------------------------------------------------------- API

func _gun_kopya(tarih: String) -> Dictionary:
	_kilit.lock()
	var g: Dictionary = (_gunler[tarih] as Dictionary).duplicate(true) if _gunler.has(tarih) else _gun_iskelet(tarih)
	_kilit.unlock()
	return _donustur(g)


## Çıktıya sıralı listeleri ekler (calisan_sira, sirket_sira).
static func _donustur(g: Dictionary) -> Dictionary:
	var cs: Array = []
	for ad in g["calisan"]:
		var c: Dictionary = (g["calisan"][ad] as Dictionary).duplicate()
		c["ad"] = ad
		cs.append(c)
	cs.sort_custom(func(a, b): return int(a["sn"]) > int(b["sn"]) or (int(a["sn"]) == int(b["sn"]) and String(a["ad"]) < String(b["ad"])))
	var ss: Array = []
	for s in g["sirket_dagilim"]:
		ss.append({"sirket": s, "ekip_sn": int(g["sirket_dagilim"][s]["ekip_sn"]), "gorev": int(g["sirket_dagilim"][s]["gorev"])})
	ss.sort_custom(func(a, b): return int(a["ekip_sn"]) > int(b["ekip_sn"]) or (int(a["ekip_sn"]) == int(b["ekip_sn"]) and String(a["sirket"]) < String(b["sirket"])))
	g["calisan_sira"] = cs
	g["sirket_sira"] = ss
	return g


## Tek gün ("YYYY-MM-DD"): {tarih, sen_sn, ekip_sn, overtime_sn, yokken_sn, gece_sn, mesaj, gorev{isci,adim,tur}, gorev_toplam,
## sirket_dagilim{s:{ekip_sn,gorev}}, calisan{ad:{tur,sn,gorev,arac,araclar,sirketler,verilen_is,adim}}, yogunluk_egri[96],
## rekor_eszaman, en_yogun_saat, calisan_sira[], sirket_sira[]}. Veri yoksa sıfırlı iskelet.
func gun(tarih: String) -> Dictionary:
	return _gun_kopya(tarih)


## [bas, bit] (dahil) toplamları + günlük liste. overtime = max(0, toplam ekip − toplam sen). yogunluk_egri: veri olan günlerin ortalaması.
func aralik(bas: String, bit: String) -> Dictionary:
	var top := _gun_iskelet(bas)
	top["bas"] = bas
	top["bit"] = bit
	top.erase("tarih")
	var gunler: Array = []
	var egri_top: Array = top["yogunluk_egri"]
	var veri_gun := 0
	var tarih := bas
	var n := 0
	while tarih <= bit and n < 800:
		var g := _gun_kopya(tarih)
		gunler.append({"tarih": tarih, "sen_sn": g["sen_sn"], "ekip_sn": g["ekip_sn"], "overtime_sn": g["overtime_sn"], "yokken_sn": g["yokken_sn"],
			"gece_sn": g["gece_sn"], "gorev_toplam": g["gorev_toplam"], "rekor_eszaman": g["rekor_eszaman"], "en_yogun_saat": g["en_yogun_saat"]})
		for alan in ["sen_sn", "ekip_sn", "yokken_sn", "gece_sn", "mesaj"]:
			top[alan] += int(g[alan])
		for alan in ["isci", "adim", "tur"]:
			top["gorev"][alan] += int(g["gorev"][alan])
		top["rekor_eszaman"] = maxi(int(top["rekor_eszaman"]), int(g["rekor_eszaman"]))
		for s in g["sirket_dagilim"]:
			var k := _sirket_kaydi(top, s)
			k["ekip_sn"] += int(g["sirket_dagilim"][s]["ekip_sn"])
			k["gorev"] += int(g["sirket_dagilim"][s]["gorev"])
		for ad in g["calisan"]:
			var gc: Dictionary = g["calisan"][ad]
			var c := _calisan_kaydi(top, ad, String(gc["tur"]))
			c["sn"] += int(gc["sn"])
			c["gorev"] += int(gc["gorev"])
			c["adim"] += int(gc["adim"])
			c["verilen_is"] += int(gc["verilen_is"])
			_arac_ekle(c, gc)
			for s in gc["sirketler"]:
				c["sirketler"][s] = int(c["sirketler"].get(s, 0)) + int(gc["sirketler"][s])
		if int(g["ekip_sn"]) > 0:
			veri_gun += 1
			for k in KOVA:
				egri_top[k] = float(egri_top[k]) + float(g["yogunluk_egri"][k])
		tarih = tarih_ekle(tarih, 1)
		n += 1
	if veri_gun > 0:
		for k in KOVA:
			egri_top[k] = snappedf(float(egri_top[k]) / veri_gun, 0.001)
	top["overtime_sn"] = maxi(0, int(top["ekip_sn"]) - int(top["sen_sn"]))
	top["gorev_toplam"] = int(top["gorev"]["isci"]) + int(top["gorev"]["adim"])
	top["en_yogun_saat"] = en_yogun_saat(egri_top)
	top["gunler"] = gunler
	for s in top["sirket_dagilim"]:
		top["sirket_dagilim"][s]["ekip_sn"] = int(top["sirket_dagilim"][s]["ekip_sn"])
	for ad in top["calisan"]:
		top["calisan"][ad]["sn"] = int(top["calisan"][ad]["sn"])
	return _donustur(top)


func bugun() -> Dictionary:
	return gun(bugun_anahtar())


## Bu hafta (Pazartesi–bugün).
func hafta() -> Dictionary:
	var b := bugun_anahtar()
	return aralik(hafta_baslangici(b), b)


## Bu ay (ayın 1'i–bugün).
func ay() -> Dictionary:
	var b := bugun_anahtar()
	return aralik(b.substr(0, 8) + "01", b)


## Son 7 gün (bugün dahil, eskiden yeniye): [{tarih, sen_sn, ekip_sn}]
func son7() -> Array:
	var sonuc: Array = []
	var b := bugun_anahtar()
	for i in range(6, -1, -1):
		var t := tarih_ekle(b, -i)
		var g := _gun_kopya(t)
		sonuc.append({"tarih": t, "sen_sn": g["sen_sn"], "ekip_sn": g["ekip_sn"]})
	return sonuc


## Ayın çalışanı (yalnız işçiler; en çok süre, eşitlikte çok görev). ay: "YYYY-MM" (boş: bu ay). Veri yoksa {}.
func ayin_calisani(ay_anahtari: String = "") -> Dictionary:
	if ay_anahtari == "":
		ay_anahtari = bugun_anahtar().substr(0, 7)
	var son := tarih_ekle(ay_anahtari + "-28", 4)
	var bit := tarih_ekle(son.substr(0, 8) + "01", -1)
	var a := aralik(ay_anahtari + "-01", bit)
	var en := {}
	for c in a["calisan_sira"]:
		if String(c["tur"]) != "isci":
			continue
		if en.is_empty() or int(c["sn"]) > int(en["sn"]) or (int(c["sn"]) == int(en["sn"]) and int(c["gorev"]) > int(en["gorev"])):
			en = {"ad": String(c["ad"]), "gorev": int(c["gorev"]), "sn": int(c["sn"])}
	return en


## Çalışan kariyeri: {ad, tur, bulundu, gorev{toplam,hafta,bugun}, sn_toplam, ort_gorev_sn, arac_cagrisi, sirketler[{sirket,sn}] (ilk 3),
## son_gorevler[{baslik,sn,sirket}] (son 5), sevdigi_arac, unvan, araclar{}}
func kariyer(ad: String) -> Dictionary:
	var k := {"ad": ad, "tur": "", "bulundu": false, "gorev": {"toplam": 0, "hafta": 0, "bugun": 0}, "sn_toplam": 0, "ort_gorev_sn": 0,
		"arac_cagrisi": 0, "sirketler": [], "son_gorevler": [], "sevdigi_arac": "", "unvan": "", "araclar": {}}
	var bugun := bugun_anahtar()
	var hb := hafta_baslangici(bugun)
	var sirket_sn := {}
	var ekip := {}   # v9.2: tüm çalışanların araç sayıları (unvan = ekipten AYIRAN araç; yoksa herkes "Bash ustası" çıkıyordu) # dil: yok (yorum)
	_kilit.lock()
	# v9.4.2: müdür masaları ekranda "Juno #4" diye numaralı, puantaj ise şirket müdürünü tek adla ("Juno") tutar.
	# Numaralı adın kendi kaydı yoksa temel adın (şirketin tüm müdür masaları) kaydı gösterilir.
	var rx := RegEx.new()
	rx.compile("^(.+?) #\\d+$")
	var rm := rx.search(ad)
	if rm != null:
		var var_mi := false
		for tarih in _gunler:
			if (_gunler[tarih]["calisan"] as Dictionary).has(ad):
				var_mi = true
				break
		if not var_mi:
			ad = rm.get_string(1)
			k["birlesik"] = true   # kart: "tüm müdür masaları birlikte" # dil: yok (yorum)
	k["kayit_ad"] = ad   # puantajdaki gerçek kayıt adı (kart müdür ek sayıları için bunu kullanır)
	for tarih in _gunler:
		var hepsi: Dictionary = _gunler[tarih]["calisan"]
		for kim in hepsi:
			var ca = hepsi[kim]
			if ca is Dictionary and ca.get("araclar") is Dictionary:
				for a in ca["araclar"]:
					ekip[a] = int(ekip.get(a, 0)) + int(ca["araclar"][a])
		var c = hepsi.get(ad)
		if c == null:
			continue
		k["bulundu"] = true
		k["tur"] = String(c["tur"])
		k["gorev"]["toplam"] += int(c["gorev"])
		if String(tarih) >= hb and String(tarih) <= bugun:
			k["gorev"]["hafta"] += int(c["gorev"])
		if String(tarih) == bugun:
			k["gorev"]["bugun"] += int(c["gorev"])
		k["sn_toplam"] += int(c["sn"])
		k["arac_cagrisi"] += int(c["arac"])
		for a in c["araclar"]:
			k["araclar"][a] = int(k["araclar"].get(a, 0)) + int(c["araclar"][a])
		for s in c["sirketler"]:
			sirket_sn[s] = int(sirket_sn.get(s, 0)) + int(c["sirketler"][s])
	var sc := _sirket_coz()
	var gorevler: Array = []
	var bitenler := 0
	var biten_sn := 0.0
	var mudur_onbellek := {}
	for yol in _dosyalar:
		var r: Dictionary = _dosyalar[yol]
		if r["t"] != "i":
			continue
		var s := _isci_sirketi(r, sc)
		var sahibi := _mudur_adi(s, mudur_onbellek)
		var isci_mi := Isimler.isci_ad(String(r["agent"])) == ad
		if not isci_mi and not (sahibi == ad):
			continue
		if bool(r["bitti"]):   # işçi: kendi bitirdikleri; müdür: verdiği ve biten işçi görevleri (önceden müdürde hep ≈0 dk)
			bitenler += 1
			biten_sn += aktif_sn(r)
		if bool(r["bitti"]) or not isci_mi:
			gorevler.append({"baslik": String(r["desc"]), "sn": int(roundf(aktif_sn(r))), "sirket": s, "_t": float(r["ts_son"])})
	_kilit.unlock()
	if bitenler > 0:
		k["ort_gorev_sn"] = int(roundf(biten_sn / bitenler))
	var sl: Array = []
	for s in sirket_sn:
		sl.append({"sirket": s, "sn": int(sirket_sn[s])})
	sl.sort_custom(func(a, b): return int(a["sn"]) > int(b["sn"]) or (int(a["sn"]) == int(b["sn"]) and String(a["sirket"]) < String(b["sirket"])))
	k["sirketler"] = sl.slice(0, 3)
	gorevler.sort_custom(func(a, b): return float(a["_t"]) > float(b["_t"]))
	var son5: Array = []
	for g in gorevler.slice(0, 5):
		son5.append({"baslik": g["baslik"], "sn": g["sn"], "sirket": g["sirket"]})
	k["son_gorevler"] = son5
	var en_ad := ""
	var en_n := 0
	for a in k["araclar"]:
		var n := int(k["araclar"][a])
		if n > en_n or (n == en_n and String(a) < en_ad):
			en_n = n
			en_ad = String(a)
	k["sevdigi_arac"] = en_ad
	k["imza_arac"] = imza_araci(k["araclar"], ekip)
	k["unvan"] = arac_unvani(String(k["imza_arac"]) if String(k["imza_arac"]) != "" else en_ad)
	return k


## Kişinin "imza" aracı: payı ekip payından en çok YÜKSEK olan araç (en az 3 çağrı ve kişinin çağrılarının %5'i).
## Herkes en çok Bash kullandığı için "en çok kullanılan" ayırt etmez; oran (lift) ayırt eder. Eşitlikte çok kullanılan, sonra ad.
static func imza_araci(kisi: Dictionary, ekip: Dictionary) -> String:
	var tk := 0
	for a in kisi:
		tk += int(kisi[a])
	var te := 0
	for a in ekip:
		te += int(ekip[a])
	if tk == 0:
		return ""
	var en := ""
	var en_l := -1.0
	for a in kisi:
		var n := int(kisi[a])
		if n < 3 or float(n) < 0.05 * tk or String(a) in IMZA_DISI or String(a).ends_with("__update_plan") or String(a).ends_with("__wrap_up"):
			continue
		var l := (float(n) / tk) / ((float(ekip.get(a, n)) + 1.0) / (float(maxi(te, tk)) + 1.0))
		if l > en_l + 0.0001 or (absf(l - en_l) <= 0.0001 and (n > int(kisi.get(en, 0)) or (n == int(kisi.get(en, 0)) and String(a) < en))):
			en_l = l
			en = String(a)
	return en


static func arac_unvani(arac: String) -> String:
	if arac == "":
		return ""
	match arac:
		"Bash": return Dil.t("Bash ustası")
		"PowerShell": return Dil.t("PowerShell ustası")
		"Edit": return Dil.t("Kod cerrahı")
		"Write": return Dil.t("Dosya yazarı")
		"Read": return Dil.t("Okuma kurdu")
		"Grep": return Dil.t("Arama avcısı")
		"Glob": return Dil.t("Dosya avcısı")
		"Agent": return Dil.t("Takım kurucu")
		"WebFetch", "WebSearch": return Dil.t("Web kaşifi")
		"NotebookEdit": return Dil.t("Defter ustası")
		"Skill": return Dil.t("Yetenek ustası")
		"Monitor": return Dil.t("Nöbetçi")
		"Artifact": return Dil.t("Sayfa ustası")
	if arac.begins_with("mcp__"):
		var a := arac.to_lower()
		if a.contains("browser") or a.contains("chrome"):
			return Dil.t("Tarayıcı kaşifi")
		if a.contains("figma"):
			return Dil.t("Figma sanatçısı")
		if a.contains("screenshot"):
			return Dil.t("Ekran fotoğrafçısı")
		if a.contains("blender"):
			return Dil.t("Blender heykeltıraşı")
		if a.contains("godot"):
			return Dil.t("Godot ustası")
		return Dil.t("Konnektör ustası")
	return Dil.t("%s ustası") % arac


## İç/koordinasyon araçları unvan olamaz (kişiyi anlatmaz).
const IMZA_DISI := ["SubagentHandback", "ToolSearch", "ReadNotifications", "SendMessage", "TodoWrite", "TaskCreate", "TaskUpdate", "TaskList", "TaskGet", "TaskStop", "ListAgents", "AskUserQuestion", "ScheduleWakeup"]


# ---------------------------------------------------------------- v10.3 token defteri API
## "token" = input + cache_creation + output; "cr" = cache_read (önbellek), ayrı. Para/fiyat yok. Tekilleştirme: _token_isle.
## Dönen (kopya): {bas, bit,
##   toplam:{token, cr, istek, in, cc, out},
##   model:{ad:{token, cr, istek}}                      ad: fable | opus | sonnet | haiku | diger
##   yonetici:{token, cr, istek}, isci:{token, cr, istek}
##   oturum:{müdür_id:{token, cr, isci_token, yonetici_token, model, sirket, teslim}}   teslim = o aralıkta biten işçi sayısı   token = müdür + işçileri; model = müdürün en çok token harcadığı model
##   sirket:{ad:{token, cr}}}
func token_aralik(bas: String, bit: String) -> Dictionary:
	var ot_top := {}   # mid -> {sirket, y:{mk:[5]}, i:{mk:[5]}}
	_kilit.lock()
	for tarih in _gunler:
		if String(tarih) >= bas and String(tarih) <= bit:
			var tk = _gunler[tarih].get("token", {})
			if tk is Dictionary and tk.get("oturum") is Dictionary:
				for mid in tk["oturum"]:
					var o: Dictionary = tk["oturum"][mid]
					var g2 := {"token": {"oturum": ot_top}}
					for kol in ["y", "i"]:
						_tok_ekle(g2, String(mid), String(o.get("sirket", "")), kol, o.get(kol, {}))
					ot_top[mid]["teslim"] = int(ot_top[mid].get("teslim", 0)) + int(o.get("teslim", 0))
	_kilit.unlock()
	return _token_ozet(ot_top, bas, bit)


static func _token_ozet(ot_top: Dictionary, bas: String, bit: String) -> Dictionary:
	var top := {"token": 0, "cr": 0, "istek": 0, "in": 0, "cc": 0, "out": 0}
	var model := {}
	var yon := {"token": 0, "cr": 0, "istek": 0}
	var isc := {"token": 0, "cr": 0, "istek": 0}
	var oturum := {}
	var sirket := {}
	for mid in ot_top:
		var o: Dictionary = ot_top[mid]
		var oz := {"token": 0, "cr": 0, "isci_token": 0, "yonetici_token": 0, "model": "", "sirket": String(o["sirket"]), "teslim": int(o.get("teslim", 0))}
		var en := -1
		for kol in ["y", "i"]:
			for mk in o[kol]:
				var a: Array = o[kol][mk]
				var t := int(a[0]) + int(a[1]) + int(a[3])
				var cr := int(a[2])
				var ist := int(a[4])
				top["token"] += t
				top["cr"] += cr
				top["istek"] += ist
				top["in"] += int(a[0])
				top["cc"] += int(a[1])
				top["out"] += int(a[3])
				if not model.has(mk):
					model[mk] = {"token": 0, "cr": 0, "istek": 0}
				model[mk]["token"] += t
				model[mk]["cr"] += cr
				model[mk]["istek"] += ist
				var kim: Dictionary = yon if kol == "y" else isc
				kim["token"] += t
				kim["cr"] += cr
				kim["istek"] += ist
				oz["token"] += t
				oz["cr"] += cr
				if kol == "y":
					oz["yonetici_token"] += t
					if t > en:
						en = t
						oz["model"] = mk
				else:
					oz["isci_token"] += t
		oturum[mid] = oz
		var s := String(o["sirket"])
		if not sirket.has(s):
			sirket[s] = {"token": 0, "cr": 0}
		sirket[s]["token"] += int(oz["token"])
		sirket[s]["cr"] += int(oz["cr"])
	return {"bas": bas, "bit": bit, "toplam": top, "model": model, "yonetici": yon, "isci": isc, "oturum": oturum, "sirket": sirket}


func token_gun(tarih: String) -> Dictionary:
	return token_aralik(tarih, tarih)


func token_bugun() -> Dictionary:
	return token_gun(bugun_anahtar())


## Bu hafta (Pazartesi–bugün).
func token_hafta() -> Dictionary:
	var b := bugun_anahtar()
	return token_aralik(hafta_baslangici(b), b)


## Tek müdür (o gün): {token, cr, isci_token, yonetici_token, model, sirket, teslim}; veri yoksa sıfırlı.
func token_oturum(mid: String, tarih: String) -> Dictionary:
	var o: Dictionary = token_gun(tarih)["oturum"]
	if o.has(mid):
		return o[mid]
	return {"token": 0, "cr": 0, "isci_token": 0, "yonetici_token": 0, "model": "", "sirket": "", "teslim": 0}


## Örnek veri (yalnız OFIS_ORNEK ekran görüntüsü betiklerinin sentetik günleri): res://tests/fixtures/ornek_token.json'u gün i'ye (0..6) göre
## ölçekleyip gün kaydının "token" alanı biçiminde döner. Fikstür yoksa boş.
static func ornek_token_gun(i: int, dil: String = "tr") -> Dictionary:
	var out := {"oturum": {}}
	var yol := "res://tests/fixtures/ornek_token.json"
	if not FileAccess.file_exists(yol):
		return out
	var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
	if not (d is Dictionary):
		return out
	var carpan := 0.55 + 0.075 * float(i)
	var sirket: Dictionary = d.get("sirket", {}).get(dil, {})
	for mid in d.get("oturum", {}):
		if not sirket.has(mid):
			continue
		var o: Dictionary = d["oturum"][mid]
		var k := {"sirket": String(sirket[mid]), "y": {}, "i": {}, "teslim": int(round(float(o.get("teslim", 0)) * carpan * 1.4))}
		for kol in ["y", "i"]:
			for mk in o.get(kol, {}):
				k[kol][mk] = (o[kol][mk] as Array).map(func(x): return int(float(x) * carpan))
		out["oturum"][mid] = k
	return out


## Günlük satırlar (kronolojik). Türkçe Excel biçimi (v9.6.4–5): UTF-8 BOM, ";" ayraç, süreler tam dakika, tarih GG.AA.YYYY, okunur başlıklar.
## Başlık + her gün bir satır; saat değerleri 2 ondalık. Yazılamazsa false.
func csv_kaydet(yol: String) -> bool:
	var dizin := yol.get_base_dir()
	if dizin != "":
		DirAccess.make_dir_recursive_absolute(dizin)
	var f := FileAccess.open(yol, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))   # BOM: Excel Türkçe karakterleri ve "–" işaretini doğru okusun
	f.store_line(csv_baslik())
	var anahtarlar: Array = []
	_kilit.lock()
	anahtarlar = _gunler.keys()
	_kilit.unlock()
	anahtarlar.sort()
	for t in anahtarlar:
		var g := _gun_kopya(String(t))
		var s := [t, g["sen_sn"] / 3600.0, g["ekip_sn"] / 3600.0, g["overtime_sn"] / 3600.0,
			g["yokken_sn"] / 3600.0, g["gece_sn"] / 3600.0, g["gorev"]["isci"], g["gorev"]["adim"], g["gorev"]["tur"], g["en_yogun_saat"], g["rekor_eszaman"]]
		var tt: Dictionary = token_gun(String(t))["toplam"]   # v10.3: sona token + önbellek sütunları
		s.append(tt["token"])
		s.append(tt["cr"])
		f.store_line(csv_satir(s))
	f.close()
	return true


## Gün sonu özeti işaretleri (user://puantaj/bildirildi.json).
func bildirildi_mi(tarih: String) -> bool:
	return _bildirildi.has(tarih)


func bildirildi_isaretle(tarih: String) -> void:
	_bildirildi[tarih] = true
	DirAccess.make_dir_recursive_absolute(veri_dizini)
	var f := FileAccess.open(veri_dizini + "/bildirildi.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_bildirildi))
		f.close()


## Gün kaydı var mı (hesaplanmış).
func gun_var_mi(tarih: String) -> bool:
	return _gunler.has(tarih)


func gunler_listesi() -> Array:
	_kilit.lock()
	var l := _gunler.keys()
	_kilit.unlock()
	l.sort()
	return l


func _boyut(yol: String) -> int:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return -1
	var n := f.get_length()
	f.close()
	return n


const CSV_BASLIK := "Tarih;Sen (dk);Ekip (dk);Fazla mesai (dk);Sen yokken (dk);Gece (dk);Biten işçi görevi;Biten plan adımı;Biten tur;En yoğun saat;Rekor (aynı anda iş);Token;Önbellek token"   # dil: yok (csv_baslik() çevirir)

## Bir CSV satırı: [tarih "YYYY-MM-DD", 5 saat değeri, 3 sayı, en yoğun saat, rekor, (v10.3) token, önbellek] -> "26.11.2026;25;…".
## v9.6.5: süreler TAM DAKİKA (ondalık yok): "1,49" bazı araçlarda 149 (binlik ayraç) okunuyordu; tam sayı her yerde aynı.
## Dile göre CSV başlığı (sütun değerleri ve biçim dilden bağımsız).
static func csv_baslik() -> String:
	return Dil.t(CSV_BASLIK)

static func csv_satir(s: Array) -> String:
	var p := String(s[0]).split("-")
	var parca: Array = ["%s.%s.%s" % [p[2], p[1], p[0]] if p.size() == 3 else String(s[0])]
	for i in range(1, 6):
		parca.append(str(roundi(float(s[i]) * 60.0)))
	for i in range(6, 9):
		parca.append(str(int(s[i])))
	parca.append(String(s[9]))
	parca.append(str(int(s[10])))
	for i in range(11, s.size()):   # v10.3: token, önbellek (tam sayı)
		parca.append(str(int(s[i])))
	return ";".join(parca)
