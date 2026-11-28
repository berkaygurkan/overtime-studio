class_name Isimler
extends RefCounted
## Kalıcı çalışan isimleri (v7). Aynı işçi tipi her şirkette aynı kişidir; müdür adı şirkete bağlıdır.
## Katmanlar (sonraki öncekini ezer): kod içi varsayılan -> res://ayarlar.json "isimler" -> user://ofis_ayarlar.json "isimler".
## Kullanıcı katmanında ESKİ varsayılanlarla aynı olan değerler "elle değiştirilmemiş" sayılır ve yeni varsayılana geçer.
## Müdür sırası (QA kararı 4): ilk görüldüğünde oturuma kalıcı bir sıra numarası verilir (v10.4: user://ofis_durum.json; eskiden ofis_ayarlar.json -> mudur_sira {oturum_id: n},
## mudur_sira_son {oturum_id: son görülme}). 1 = "Geronimo", 2 = "Geronimo #2". 7 gün görünmeyen oturumun numarası boşalır.
## isle(veri): her müdüre/işçiye "ad" yazar (müdürde ayrıca "temel_ad", "sira", "rol", "yardimci"; işçide "isci_anahtar").

const ISCI_TIPLERI := ["kidemli", "uygulayici", "asset-ustasi", "test-kosucu", "tarayici"]
const SIRA_OMUR := 7.0 * 86400.0
const VARSAYILAN := {
	"mudur": {"Fluff Frenzy": "Geronimo", "MarketSuite": "Morgan", "Uğrak": "Ruby"},   # dil: yok
	"havuz": ["Felix", "Juno", "Milo", "Vera"],
	"isci": {
		"kidemli": "Ada", "uygulayici": "Max", "asset-ustasi": "Iris",
		"test-kosucu": "Otto", "tarayici": "Pip", "serbest": "Sam",
	},
}
## v5/v6 varsayılanları: kullanıcı katmanında bunlardan biri duruyorsa elle değiştirilmiş sayılmaz.
const ESKI := ["Geronimo", "Sihirbaz Selim", "Uğur Bey", "Baron Bilal", "Kaptan Kayra", "Doktor Dolores", "Maestro Mahmut",   # dil: yok
	"Profesör Tuncay", "Kodcu Kemal", "Poligon Pınar", "Kırıcı Kâzım", "Stajyer Sinan", "Serbest Ferda"]   # dil: yok

static var harita: Dictionary = {}
static var sira: Dictionary = {}          ## oturum_id -> n
static var sira_son: Dictionary = {}      ## oturum_id -> son görülme (unix sn)
static var havuz_atama: Dictionary = {}   ## şirket -> havuz adı (kalıcı)
static var sira_kat: Dictionary = {}      ## v9b: oturum_id -> numarasının verildiği kat (kat değişince numara yeniden hesaplanır)
static var kat_kayit_var := false         ## kullanıcı dosyasında "mudur_kat" var mı (yoksa ilk geçiş sıkıştırması)
static var ayar_yol := ""                 ## boşsa kalıcılık yok (yalnız bellek)
static var durum_yol := ""                ## v10.4: uygulamanın kendi tuttuğu durum (mudur_sira/_son/_kat, havuz_atama) burada; ayar dosyasına YAZILMAZ
static var _son_yazilan := 0.0

## v9b: şirket yeniden adlandırma geçişi (res://ayarlar.json "yeniden_adlandir": {"Merkez": "Ortak Ofis"}). Kullanıcı dosyasında
## isimler.mudur[eski] ve havuz_atama[eski] yeni adın altına taşınır (eski kalıcı müdür adı korunur; mudur_sira oturum kimliğine bağlı olduğundan zaten kalır).
## Yalnız taşınacak kayıt varsa dosya yazılır (yoksa dokunulmaz); yapılanlar dosyada "adlar_gecis": ["Merkez>Ortak Ofis"] olarak işaretlenir. Dosya yoksa ya da yol boşsa hiçbir şey yazılmaz.
static func gecis_uygula(yol: String) -> bool:
	if yol == "" or not FileAccess.file_exists(yol):
		return false
	var rs := {"yeniden_adlandir": AyarKaynak.sozluk("yeniden_adlandir")}   # v9.6: genel + kişisel katman
	if (rs["yeniden_adlandir"] as Dictionary).is_empty():
		return false
	return gecis_haritasi(yol, rs["yeniden_adlandir"])


## Kullanıcı dosyasında {eski: yeni} şirket adı taşımasını uygular (gecis_uygula ve dinamik proje adı ortak yolu).
static func gecis_haritasi(yol: String, harita_g: Dictionary) -> bool:
	if yol == "" or not FileAccess.file_exists(yol):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
	if not (d is Dictionary):
		return false
	var yapildi: Array = d["adlar_gecis"] if d.get("adlar_gecis") is Array else []
	var degisti := false
	for eski in harita_g:
		var yeni := String(harita_g[eski])
		var im := "%s>%s" % [eski, yeni]
		var tasindi := false
		if d.get("isimler") is Dictionary and d["isimler"].get("mudur") is Dictionary and d["isimler"]["mudur"].has(eski):
			d["isimler"]["mudur"][yeni] = d["isimler"]["mudur"][eski]
			d["isimler"]["mudur"].erase(eski)
			tasindi = true
		if d.get("havuz_atama") is Dictionary and d["havuz_atama"].has(eski):
			d["havuz_atama"][yeni] = d["havuz_atama"][eski]
			d["havuz_atama"].erase(eski)
			tasindi = true
		if d.get("mudur_kat") is Dictionary:   # eski kat adıyla kayıtlı oturumlar yeni adın aynı katı sayılır (numara korunur)
			for k in d["mudur_kat"]:
				if String(d["mudur_kat"][k]) == String(eski):
					d["mudur_kat"][k] = yeni
					tasindi = true
		if tasindi:
			if not (im in yapildi):
				yapildi.append(im)
			degisti = true
	if degisti:
		d["adlar_gecis"] = yapildi
		var f := FileAccess.open(yol, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(JSON.stringify(d))
		f.close()
	return degisti



## v9.2: dinamik şirket yeniden adlandırması (proje adı değişti): bellekteki ve kullanıcı dosyasındaki müdür adı, havuz ataması, mudur_kat yeni ada taşınır.
static func tasi(eski: String, yeni: String) -> void:
	if eski == yeni:
		return
	if harita.get("mudur") is Dictionary and (harita["mudur"] as Dictionary).has(eski) and not (harita["mudur"] as Dictionary).has(yeni):
		harita["mudur"][yeni] = harita["mudur"][eski]
		harita["mudur"].erase(eski)
	if havuz_atama.has(eski):
		if not havuz_atama.has(yeni):
			havuz_atama[yeni] = havuz_atama[eski]
		havuz_atama.erase(eski)
	for k in sira_kat.keys():
		if String(sira_kat[k]) == eski:
			sira_kat[k] = yeni
	if ayar_yol != "":
		gecis_haritasi(ayar_yol, {eski: yeni})
	if durum_yol != "" and durum_yol != ayar_yol:
		gecis_haritasi(durum_yol, {eski: yeni})


## v10.4: durum dosyası (yol "ofis_ayarlar" içeriyorsa "ofis_durum" kardeşi, aksi hâlde yolun kendisi; testlerde tek dosya).
static func durum_yolu_of(yol: String) -> String:
	if yol == "" or not yol.get_file().contains("ofis_ayarlar"):
		return yol
	return yol.get_base_dir().path_join(yol.get_file().replace("ofis_ayarlar", "ofis_durum"))


static func yukle(yol := "", durum := "-") -> void:
	gecis_uygula(yol)
	ayar_yol = yol
	durum_yol = durum_yolu_of(yol) if durum == "-" else durum
	if durum_yol != yol:
		gecis_uygula(durum_yol)
	harita = VARSAYILAN.duplicate(true)
	sira = {}
	sira_son = {}
	sira_kat = {}
	kat_kayit_var = false
	havuz_atama = {}
	var katmanlar: Array = AyarKaynak.dosyalar().slice(0, -1)   # v9.6: res katmanları (genel + kişisel) + kullanıcı dosyası
	katmanlar.append(yol)
	if durum_yol != yol:
		katmanlar.append(durum_yol)   # v10.4: eski kurulumda durum ayar dosyasındaydı; ikisi de okunur, durum dosyası ezer
	for kat in katmanlar:
		if kat == "" or not FileAccess.file_exists(kat):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(kat))
		if not (d is Dictionary):
			continue
		var kullanici: bool = kat == yol or kat == durum_yol
		if d.get("isimler") is Dictionary:
			var iz: Dictionary = d["isimler"]
			for b in ["mudur", "isci"]:
				if iz.get(b) is Dictionary:
					for k in iz[b]:
						var v := String(iz[b][k]).strip_edges()
						if v == "" or (kullanici and v in ESKI and v != String(VARSAYILAN[b].get(k, ""))):
							continue
						harita[b][k] = v
			if iz.get("havuz") is Array and (iz["havuz"] as Array).size() > 0 and not kullanici:
				harita["havuz"] = (iz["havuz"] as Array).duplicate()
		if kullanici:
			if d.get("mudur_sira") is Dictionary:
				for k in d["mudur_sira"]:
					sira[String(k)] = int(d["mudur_sira"][k])
			if d.get("mudur_sira_son") is Dictionary:
				for k in d["mudur_sira_son"]:
					sira_son[String(k)] = float(d["mudur_sira_son"][k])
			if d.get("mudur_kat") is Dictionary:
				kat_kayit_var = true
				for k in d["mudur_kat"]:
					sira_kat[String(k)] = String(d["mudur_kat"][k])
			if d.get("havuz_atama") is Dictionary:
				for k in d["havuz_atama"]:
					havuz_atama[String(k)] = String(d["havuz_atama"][k])

static func _yaz(degisim: Dictionary) -> void:
	if durum_yol == "":
		return
	var mevcut := {}
	if FileAccess.file_exists(durum_yol):
		var eski = JSON.parse_string(FileAccess.get_file_as_string(durum_yol))
		if eski is Dictionary:
			mevcut = eski
	mevcut.merge(degisim, true)
	var f := FileAccess.open(durum_yol, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(mevcut))
		f.close()

## Kullanıcı katmanına yaz (ad boşsa o anahtarı sil = varsayılana dön).
static func kaydet(yol: String, bolum: String, anahtar: String, ad: String) -> void:
	var mevcut := {}
	if FileAccess.file_exists(yol):
		var eski = JSON.parse_string(FileAccess.get_file_as_string(yol))
		if eski is Dictionary:
			mevcut = eski
	var iz: Dictionary = mevcut.get("isimler", {}) if mevcut.get("isimler") is Dictionary else {}
	var b: Dictionary = iz.get(bolum, {}) if iz.get(bolum) is Dictionary else {}
	if ad.strip_edges() == "":
		b.erase(anahtar)
	else:
		b[anahtar] = ad.strip_edges()
	iz[bolum] = b
	mevcut["isimler"] = iz
	var f := FileAccess.open(yol, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(mevcut))
		f.close()   # yazıyı diske boşalt: yukle() hemen okuyacak
	yukle(yol)

static func _bul(sozluk: Dictionary, anahtar: String) -> String:
	if sozluk.has(anahtar):
		return String(sozluk[anahtar])
	var a := anahtar.to_lower()
	for k in sozluk:
		if String(k).to_lower() == a:
			return String(sozluk[k])
	return ""

static func isci_anahtar(tip: String) -> String:
	match tip:
		"build":
			return "uygulayici"
		"explore":
			return "tarayici"
		"general":
			return "serbest"
	return tip if tip in ISCI_TIPLERI else "serbest"

static func isci_ad(tip: String) -> String:
	if harita.is_empty():
		yukle()
	var ad := _bul(harita["isci"], isci_anahtar(tip))
	return ad if ad != "" else "Sam"

## Şirketin müdür adı (numarasız). Listede yoksa havuzdan, ilk görülene sıradaki boş ad (kalıcı atanır).
static func mudur_temel(sirket: String) -> String:
	if harita.is_empty():
		yukle()
	var ad := _bul(harita["mudur"], sirket)
	if ad != "":
		return ad
	if havuz_atama.has(sirket):
		return String(havuz_atama[sirket])
	var h: Array = harita["havuz"]
	if h.is_empty():
		return Dil.t("Müdür")
	var kullanilan: Array = havuz_atama.values()
	for k in harita["mudur"]:
		kullanilan.append(harita["mudur"][k])
	var secim := ""
	for a in h:
		if not (String(a) in kullanilan):
			secim = String(a)
			break
	if secim == "":
		secim = String(h[absi(sirket.to_lower().hash()) % h.size()])
	havuz_atama[sirket] = secim
	_yaz({"havuz_atama": havuz_atama})
	return secim

static func rol_etiketi(n: int) -> String:
	return Dil.t("Müdür") if n <= 1 else Dil.t("Müdür (%d. masa)") % n   # çevrilmiş yazılır; isle() her veri turunda yeniler

## Veriyi yerinde adlandırır (idempotent).
static func isle(d: Dictionary) -> void:
	if harita.is_empty():
		yukle()
	var simdi := float(d.get("now", Time.get_unix_time_from_system()))
	var kirli := false
	var gorulen: Array = []
	for f in d.get("floors", []):
		var temel := mudur_temel(String(f.get("name", "")))
		var sirali: Array = []
		for m in f.get("managers", []):
			sirali.append(m)
		sirali.sort_custom(func(a, b):
			var aa := 1 if String(a.get("state", "")) == "away" else 0
			var bb := 1 if String(b.get("state", "")) == "away" else 0
			if aa != bb:
				return aa < bb
			var la := float(a.get("last_active", 0.0))
			var lb := float(b.get("last_active", 0.0))
			if la != lb:
				return la > lb
			return String(a.get("id", "")) < String(b.get("id", "")))
		# v9b: oturum başka bir kata geçtiyse eski kattaki numarası taşınmaz (o katta yeniden hesaplanır)
		var kat_adi := String(f.get("name", ""))
		for m in sirali:
			var id0 := String(m.get("id", ""))
			if sira_kat.has(id0) and String(sira_kat[id0]) != kat_adi and sira.has(id0):
				sira.erase(id0)
				kirli = true
		# v9b ilk geçiş (kat kaydı hiç yok): numaraları boşluklu katlar (kat değiştirmiş oturumların izi) 1..k sıkıştırılır, sıra korunur
		if not kat_kayit_var:
			var numarali: Array = []
			for m in sirali:
				if sira.has(String(m.get("id", ""))):
					numarali.append(m)
			numarali.sort_custom(func(a, b): return int(sira[String(a.get("id", ""))]) < int(sira[String(b.get("id", ""))]))
			for i in numarali.size():
				var idn := String(numarali[i].get("id", ""))
				if int(sira[idn]) != i + 1:
					sira[idn] = i + 1
					kirli = true
		# numarası olanlar korunur (çakışmada sonraki yeniden numaralanır); yeniler en küçük boş numarayı alır
		var kullanilan := {}
		var yeniler: Array = []
		for m in sirali:
			var id := String(m.get("id", ""))
			if sira.has(id) and int(sira[id]) >= 1 and not kullanilan.has(int(sira[id])):
				kullanilan[int(sira[id])] = true
			else:
				yeniler.append(m)
		for m in yeniler:
			var n := 1
			while kullanilan.has(n):
				n += 1
			kullanilan[n] = true
			sira[String(m.get("id", ""))] = n
			kirli = true
		for m in sirali:
			var id := String(m.get("id", ""))
			var n := int(sira[id])
			gorulen.append(id)
			if not sira_kat.has(id) or String(sira_kat[id]) != kat_adi:
				sira_kat[id] = kat_adi
				kirli = true
			sira_son[id] = simdi
			m["temel_ad"] = temel
			m["sira"] = n
			m["yardimci"] = n - 1
			m["kisi_ad"] = temel if n == 1 else "%s #%d" % [temel, n]   # v10.2: kişi kimliği (görünüş tohumu, kariyer); görünen ad aşağıda
			m["direktor"] = String(m.get("model", "")) == "fable"   # v10.1: Fable müdür = Stüdyo Direktörü
			m["serit_harf"] = ""
			if m["direktor"]:
				m["rol"] = Dil.t("Stüdyo Direktörü")
			elif String(m.get("rutbe", "")) == "serit":
				m["rol"] = Dil.t("Şerit yöneticisi")
			else:
				m["rol"] = rol_etiketi(n)
			for w in m.get("workers", []):
				w["ad"] = isci_ad(String(w.get("type", "")))
				w["isci_anahtar"] = isci_anahtar(String(w.get("type", "")))
		# v10.2: şerit yöneticileri sıra artan A, B, C… (bu katta); görünen ad rol birincil, kişi adı ikincil (kisi_ad)
		var seritler: Array = []
		for m in sirali:
			if String(m.get("rutbe", "")) == "serit" and String(m.get("serit", "")) != "" and not bool(m["direktor"]):
				seritler.append(m)
		seritler.sort_custom(func(a, b): return int(a["sira"]) < int(b["sira"]))
		for i in seritler.size():
			seritler[i]["serit_harf"] = char(65 + i % 26)
		for m in sirali:
			var et := String(m.get("serit", ""))
			if bool(m["direktor"]):
				m["ad"] = Dil.t("Direktör")   # ★ metinde yok (Nunito'da glif yok): yıldızı çizim katmanı vektörle koyar
			elif String(m["serit_harf"]) != "":
				m["ad"] = "%s · %s" % [m["serit_harf"], et]
			elif String(m.get("rutbe", "")) == "" and et != "":
				m["ad"] = et
			else:
				m["ad"] = m["kisi_ad"]
	# 7 gün görünmeyenlerin numarası boşalır
	for id in sira.keys():
		if not (id in gorulen) and simdi - float(sira_son.get(id, simdi)) > SIRA_OMUR:
			sira.erase(id)
			sira_son.erase(id)
			kirli = true
	for id in sira_kat.keys():
		if not sira.has(id):
			sira_kat.erase(id)
	if not kat_kayit_var and not gorulen.is_empty():
		kat_kayit_var = true
		kirli = true
	if kirli or simdi - _son_yazilan > 3600.0:
		_son_yazilan = simdi
		_yaz({"mudur_sira": sira, "mudur_sira_son": sira_son, "mudur_kat": sira_kat})
