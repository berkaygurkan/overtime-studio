class_name Okuyucu
extends RefCounted
## Claude Code transcript okuyucusu (SALT OKUR, hiçbir dosyaya yazmaz).
## ~/.claude/projects/<proje>/<oturum>.jsonl + <oturum>/subagents/agent-*.{jsonl,meta.json}
## Dosya biçimi resmî API değil: Claude Code değişirse yalnız bu dosya düzeltilir.
## Çıktı biçimi: VERI_SOZLESMESI.md

const KAT_PENCERESI := 48 * 3600.0     # bu süreden eski projeler kat olarak gösterilmez
const ISCI_PENCERESI := 3 * 3600.0     # biten işçiler bu kadar süre masada kalır
const MUDUR_ESKI := 6 * 3600.0         # bu kadar sessiz müdür: away
const MUDUR_BOSTA := 30 * 60.0         # bu kadar sessiz müdür: idle
const BEKLIYOR_PENCERESI := 3 * 3600.0 # turu biten müdür bu süre "!" gösterir
const CALISIYOR_ESIK := 3 * 60.0       # tur bitmedi + bu süreden yeni yazım: working
const ISCI_UYUKLUYOR := 5 * 60.0       # işçi bitmedi + bu kadar yazmıyor: stale
const KUYRUK_BAYT := 1024 * 1024       # büyük JSONL'nin yalnız sonu okunur
const KUYRUK_BUYUK := 4 * 1024 * 1024 # plan başı kuyrukta yoksa bir kez daha geniş oku
const MAX_MUDUR := 30
const BEKLEYEN_ARAC_ESKI := 3 * 3600.0 # sonucu gelmemiş araç bu süreden eskiyse "stale" (çalışıyor sayılmaz)
const MAX_ISCI := 6
const ISCI_ARAC_ESKI := 3600.0         # v9c: işçinin sonucu gelmemiş aracı (uzun Bash) bu süreden yeniyse işçi hâlâ "working"
const ISCI_ARKA_ESKI := 4 * 3600.0     # v9c: işçinin bildirimi gelmemiş arka plan görevi (run_in_background) bu süreden yeniyse "working"
const ALT_PENCERE := 30 * 86400.0      # v9b: alt proje (Uğrak) klasörlerinde bu kadar eski oturumlar okunur (katlama için)
const ILK_BAYT := 128 * 1024           # v9b: ilk insan isteği için baştan okunan en çok bayt
const GIZLI_AD := "Diğer"              # v9b: gizli klasör oturumlarının Puantaj şirket adı   # dil: yok
const ESLEME_SURUM := 4               # v9b: şirket eşleme mantığı değişince artar (Puantaj imzasına girer)

var kok: String
var ad_haritasi: Dictionary = {}       # klasör son adı -> görünen kat adı
var sirketler: Dictionary = {}          # şirket (kat) adı -> anahtar kelime listesi
var gruplar: Dictionary = {}            # v9b: ana şirket -> [alt proje]  ("Başka": ["Uğrak"])   # dil: yok
var katla_gun := 7.0                    # v9b: alt proje bu kadar gün etkinlik göstermediyse ana kata katlanır
var oturum_sirket: Dictionary = {}      # v9b: elle eşleme {oturum_kimliği_öneki: şirket}
var proje_klasoru: Dictionary = {}      # v9.2: şirket -> proje klasörü (elle; yoksa oturumların tek ortak cwd'si)
var ad_sabit: Array = []                # v9.2: otomatik proje adıyla yeniden adlandırılmayacak şirketler
var dinamik_adlar: Dictionary = {}      # v9.2: bu çalışmada yapılan yeniden adlandırmalar {eski: yeni}
var son_yeniden: Array = []             # v9.2: son katlari_kur çağrısında yapılanlar [[eski, yeni]]
var gizli_klasorler: Array = []         # v9b: bu desenlere uyan klasörlerdeki oturumlar kat olmaz (Puantaj'da "Diğer")   # dil: yok
var _kilit: Dictionary = {}             # v9b: oturum kimliği -> {baslik, imza, ad} (ilk içerik eşleşmesi kilitlenir)
var _sirket_kilit := Mutex.new()         # görünüm ve Puantaj iş parçacıkları aynı kilidi paylaşır
var _bas_onbellek: Dictionary = {}      # yol -> ilk insan isteği (baş değişmez)
var _onbellek: Dictionary = {}         # yol -> {mtime, size, veri}
var baglam_ayar := {"pencere": 1000000, "uyari": 300000, "devir": 400000}   # v10a: bağlam halkası (ayarlar.json "baglam")
var kat_ad_elle: Dictionary = {}        # v9.6: kullanıcının arayüzden verdiği kat adları {eski ad: yeni ad} (otomatik adı ezer, geri çevrilmez)
var _ayar_surum := 0                    # v9.6: AyarKaynak.surum değişince tara() ayarları yeniden yükler
var son_hata := ""                      # Çok sağlayıcılı okuyucu için son tarama hatası (iç kullanım)


## v9.6: ayarları (genel + kişisel + kullanıcı katmanı) baştan okur; oturum kilitleri sıfırlanır (taşınan oturum yeniden çözülsün).
func yeniden_yukle() -> void:
	_sirket_kilit.lock()
	ad_haritasi = {}
	sirketler = {}
	gruplar = {}
	oturum_sirket = {}
	proje_klasoru = {}
	ad_sabit = []
	gizli_klasorler = []
	kat_ad_elle = {}
	_kilit = {}
	_ayarlari_yukle()
	_sirket_kilit.unlock()


func _init(kok_yolu: String = "") -> void:
	if kok_yolu == "":
		kok_yolu = OS.get_environment("OFIS_KOK")
	if kok_yolu == "":
		kok_yolu = PlatformYol.ev() + "/.claude/projects"   # Windows %USERPROFILE%, macOS $HOME
	kok = kok_yolu
	_ayarlari_yukle()


func _ayarlari_yukle() -> void:
	for yol in AyarKaynak.dosyalar():
		if not FileAccess.file_exists(yol):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
		if d is Dictionary and d.get("kat_adlari") is Dictionary:
			ad_haritasi.merge(d["kat_adlari"], true)
		if d is Dictionary and d.get("sirketler") is Dictionary:
			for k in d["sirketler"]:
				if d["sirketler"][k] is Array:
					sirketler[String(k)] = d["sirketler"][k]
		if d is Dictionary and d.get("gruplar") is Dictionary:
			for k in d["gruplar"]:
				if d["gruplar"][k] is Array:
					gruplar[String(k)] = d["gruplar"][k]
		if d is Dictionary and d.get("katla_gun") != null:
			katla_gun = maxf(0.0, float(d["katla_gun"]))
		if d is Dictionary and d.get("gizli_klasorler") is Array:
			for p in d["gizli_klasorler"]:
				if not (String(p) in gizli_klasorler):
					gizli_klasorler.append(String(p))
		if d is Dictionary and d.get("proje_klasoru") is Dictionary:
			for k in d["proje_klasoru"]:
				proje_klasoru[String(k)] = String(d["proje_klasoru"][k])
		if d is Dictionary and d.get("ad_sabit") is Array:
			for a in d["ad_sabit"]:
				if not (String(a) in ad_sabit):
					ad_sabit.append(String(a))
		if d is Dictionary and d.get("kat_ad_elle") is Dictionary:
			for k in d["kat_ad_elle"]:
				var v := String(d["kat_ad_elle"][k]).strip_edges()
				if v != "":
					kat_ad_elle[String(k)] = v
		if d is Dictionary and d.get("baglam") is Dictionary:
			for k in ["pencere", "uyari", "devir"]:
				if d["baglam"].get(k) != null and int(d["baglam"][k]) > 0:
					baglam_ayar[k] = int(d["baglam"][k])
		if d is Dictionary and d.get("oturum_sirket") is Dictionary:
			for k in d["oturum_sirket"]:
				oturum_sirket[String(k)] = String(d["oturum_sirket"][k])


func tara(simdi: float = -1.0) -> Dictionary:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	var d := {"now": simdi, "floors": katlari_kur(ham_oturumlar(simdi), simdi)}
	if son_hata != "":
		d["error"] = son_hata
	return d


## Claude oturumlarını katlara çevirmeden döndürür. Çok sağlayıcılı okuyucu bunları
## diğer sağlayıcıların normalize kayıtlarıyla birleştirir. Biçim: [{m, proje, mt, ilk}].
func ham_oturumlar(simdi: float = -1.0) -> Array:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	son_hata = ""
	var da := DirAccess.open(kok)
	if da == null:
		son_hata = "klasör yok: " + kok   # dil: yok (iç hata anahtarı; plaza begins_with ile gizler)
		return []
	if _ayar_surum != AyarKaynak.surum:   # v9.6: arayüzden düzenleme yapıldı
		_ayar_surum = AyarKaynak.surum
		yeniden_yukle()
	local_tara()
	var oturumlar: Array = []   # {m, proje, pdir}
	for pdir in da.get_directories():
		var pyol := kok + "/" + pdir
		var pda := DirAccess.open(pyol)
		if pda == null:
			continue
		for f in pda.get_files():
			if not f.ends_with(".jsonl"):
				continue
			var fyol := pyol + "/" + f
			var mt := float(FileAccess.get_modified_time(fyol))
			if simdi - mt > KAT_PENCERESI:
				# v9b: yalnız alt proje (Uğrak) klasörlerinde 30 güne kadar oku; katlama kararı için (görünürlük katlari_kur'da)
				if simdi - mt > ALT_PENCERE or not _alt_klasor_mu(pdir):
					continue
			var m := _mudur_oku(fyol, f.get_basename(), mt, simdi)
			if m.is_empty():
				continue
			oturumlar.append({"m": m, "proje": _proje_yolu(String(m.get("_cwd", "")), pdir), "mt": mt, "ilk": _ilk_istek(fyol)})
	return oturumlar


## pdir (transcript klasör adı) bir alt projeye (gruplar değerleri) ait mi? ad_haritasi anahtarlarının klasör adında geçmesine bakar.
func _alt_klasor_mu(pdir: String) -> bool:
	var p := pdir.to_lower()
	for ana in gruplar:
		for alt in gruplar[ana]:
			for k in ad_haritasi:
				if String(ad_haritasi[k]) == String(alt) and p.find(String(k).to_lower().replace("/", "-")) >= 0:
					return true
	return false


## Oturumdaki ilk GERÇEK insan isteğinin başı (≤400 karakter, markdown'suz). Dosyanın başından sınırlı bayt okunur; ucuz bir şirket sinyali.
func _ilk_istek(fyol: String) -> String:
	if _bas_onbellek.has(fyol):
		return String(_bas_onbellek[fyol])
	var f := FileAccess.open(fyol, FileAccess.READ)
	if f == null:
		return ""
	var n := f.get_length()
	var buf := f.get_buffer(mini(n, ILK_BAYT))
	f.close()
	var satirlar := buf.get_string_from_utf8().split("\n", false)
	var say := satirlar.size() if n <= ILK_BAYT else satirlar.size() - 1   # sığmayan son satır yarım
	var sonuc := ""
	for i in say:
		var s: String = satirlar[i]
		if not s.begins_with("{\"parentUuid\"") or s.substr(0, 400).find("\"type\":\"user\"") < 0:
			continue
		var r = JSON.parse_string(s)
		if not (r is Dictionary) or r.get("isSidechain", false) or r.get("isMeta", false):
			continue
		var msg = r.get("message", {})
		if not (msg is Dictionary):
			continue
		var ic = msg.get("content", "")
		var t := ""
		if ic is String:
			t = ic
		elif ic is Array and ic.size() > 0 and ic[0] is Dictionary:
			if String(ic[0].get("type", "")) == "tool_result":
				continue
			t = String(ic[0].get("text", ""))
		t = t.strip_edges()
		if t == "" or t.begins_with("<") or t.begins_with("Caveat:") or t.begins_with("[Request interrupted") or _gorev_mi(r.get("origin", msg.get("origin")), t):
			continue
		sonuc = _kisalt(Yazi.duz(t.substr(0, 600)), 400)
		break
	if sonuc != "" or n >= ILK_BAYT:
		_bas_onbellek[fyol] = sonuc
	return sonuc


## Oturumlardan katları kurar (saf; testler çağırır). Kat anahtarı = kat/şirket adı (benzersiz).
## Oturum: {m, proje, mt?, ilk?}. Şirket: sirket_coz (elle eşleme -> başlık -> son istek + güncel iş -> ilk istek -> cwd yol parçaları).
## v9b: gruplar (Başka ⊃ Uğrak): alt proje katla_gun gündür sessizse ayrı kat olmaz, oturumları ana kata taşınır
## (yönetici "alt_oda" alanı) ve ana katın alt_odalar listesine {ad, oturum_sayisi, son_etkinlik} eklenir. Etkinlik dönünce kat geri gelir.
## Kat görünürlüğü: dosya mtime'ı son 48 saatte (mt yoksa görünür). Kat sırası: grup üyeleri bitişik (ana önce).
func katlari_kur(oturumlar: Array, simdi := -1.0) -> Array:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	# alt klasör oturumları üst projeye katılır (yol bazında)
	var yollar: Array = []
	for o in oturumlar:
		if not (o["proje"] in yollar):
			yollar.append(o["proje"])
	yollar.sort_custom(func(a, b): return String(a).length() < String(b).length())
	var genis_kokler := [PlatformYol.ev().replace("\\", "/").trim_suffix("/").to_lower(), "/", "/tmp", "/private/tmp"]
	for o in oturumlar:
		for ust in yollar:
			var ust_metin := String(ust).replace("\\", "/").trim_suffix("/")
			if ust_metin.to_lower() in genis_kokler or (ust_metin.length() == 2 and ust_metin[1] == ":"):
				continue   # ev/kök/geçici dizin bir proje değildir; tüm oturumları üstüne toplamaz
			if ust != o["proje"] and String(o["proje"]).to_lower().begins_with(ust_metin.to_lower() + "/"):
				o["proje"] = ust
				break
	# şirket ataması
	var alt_ana: Dictionary = {}   # alt proje -> ana şirket
	for ana in gruplar:
		for alt in gruplar[ana]:
			alt_ana[String(alt)] = String(ana)
	var liste: Dictionary = {}     # şirket -> [oturum]
	for o in oturumlar:
		if gizli_mi(String(o["proje"])):
			continue   # v9b: kişisel/geçici klasör: kat olmaz
		var m: Dictionary = o["m"]
		var ad := sirket_coz({"id": m.get("id", ""), "baslik": m.get("title", ""), "son_istek": m.get("_son_istek", ""),
			"guncel_is": m.get("guncel_is", ""), "ilk_istek": o.get("ilk", ""), "proje": o["proje"]})
		o["_ad"] = ad
		if not liste.has(ad):
			liste[ad] = []
		liste[ad].append(o)
	_kimlik_uygula(liste, alt_ana)
	# görünürlük + katlama
	var kullan: Dictionary = {}    # şirket -> görünecek oturumlar
	var alt_odalar: Dictionary = {}  # ana şirket -> [{ad, oturum_sayisi, son_etkinlik}]
	var tasinan: Dictionary = {}   # ana şirket -> katlanan alt projelerin görünür oturumları
	for ad in liste:
		var hepsi: Array = liste[ad]
		var gorunur: Array = []
		for o in hepsi:
			if not o.has("mt") or simdi - float(o["mt"]) <= KAT_PENCERESI:
				gorunur.append(o)
		if not alt_ana.has(ad):
			if not gorunur.is_empty():
				kullan[ad] = gorunur
			continue
		var son := 0.0
		for o in hepsi:
			son = maxf(son, float(o["m"]["last_active"]))
		if simdi - son <= katla_gun * 86400.0:
			# alt proje etkin: ayrı kat. 48 saatte oturum yoksa katla_gun penceresindekiler gösterilir
			if gorunur.is_empty():
				for o in hepsi:
					if simdi - float(o["m"]["last_active"]) <= katla_gun * 86400.0:
						gorunur.append(o)
			if not gorunur.is_empty():
				kullan[ad] = gorunur
		else:
			var ana: String = alt_ana[ad]
			if not alt_odalar.has(ana):
				alt_odalar[ana] = []
			alt_odalar[ana].append({"ad": ad, "oturum_sayisi": hepsi.size(), "son_etkinlik": son})
			if not tasinan.has(ana):
				tasinan[ana] = []
			for o in gorunur:
				o["m"]["alt_oda"] = ad
				tasinan[ana].append(o)
	for ana in tasinan:
		if not tasinan[ana].is_empty():
			kullan[ana] = (kullan[ana] if kullan.has(ana) else []) + tasinan[ana]
	# katlar
	var katlar: Dictionary = {}  # kat adı -> kat
	for ad in kullan:
		var uyeler: Array = kullan[ad]
		var kat := {"key": ad, "name": ad, "path": "", "klasor": proje_klasoru_bul(ad, liste.get(ad, [])), "last_active": 0.0, "lit": false, "managers": [], "grup": ""}
		if gruplar.has(ad):
			kat["grup"] = ad
			kat["alt_odalar"] = alt_odalar.get(ad, [])
		elif alt_ana.has(ad):
			kat["grup"] = alt_ana[ad]
		var sirali: Array = uyeler.duplicate()
		sirali.sort_custom(func(a, b): return float(a["m"]["last_active"]) < float(b["m"]["last_active"]))
		for o in sirali:   # en yeni sonda: path en yeni oturumunki olur (eski davranış: >= ile)
			var m: Dictionary = o["m"]
			m.erase("_cwd")
			m.erase("_son_istek")
			kat["managers"].append(m)
			kat["path"] = o["proje"]
			kat["last_active"] = maxf(kat["last_active"], m["last_active"])
			if m["state"] in ["working", "delegating", "waiting"]:
				kat["lit"] = true
		katlar[ad] = kat
	var sirali_katlar: Array = []
	for kat in katlar.values():
		kat["managers"].sort_custom(_mudur_sirasi)
		kat["managers"] = kat["managers"].slice(0, MAX_MUDUR)
		sirali_katlar.append(kat)
	sirali_katlar.sort_custom(func(a, b): return a["last_active"] > b["last_active"])
	# grup üyeleri bitişik: blok, üyelerin en yenisinin yerinde; ana önce, sonra altlar (etkinlik sırasıyla)
	var sonuc: Array = []
	var yazildi: Dictionary = {}
	for kat in sirali_katlar:
		var g := String(kat["grup"])
		if g == "":
			sonuc.append(kat)
		elif not yazildi.has(g):
			yazildi[g] = true
			for k2 in sirali_katlar:
				if String(k2["name"]) == g and String(k2["grup"]) == g:
					sonuc.append(k2)
			for k2 in sirali_katlar:
				if String(k2["grup"]) == g and String(k2["name"]) != g:
					sonuc.append(k2)
	return sonuc


## Şirket çözümü (tek yer; Puantaj da kullanır). g: {id, baslik, son_istek, guncel_is, ilk_istek, proje}.
## Sıra: elle eşleme (oturum kimliği öneki) -> başlık -> son istek + güncel iş -> ilk istek -> cwd yol parçalarından kat adı.
func sirket_coz(g: Dictionary) -> String:
	var ad := sirket_icerik(g)
	if ad == "":
		ad = _kat_adi(String(g.get("proje", "")))
	return ad


## Yalnız İÇERİK sinyalleri (elle eşleme, başlık, son istek + güncel iş, ilk istek); cwd'ye bakmaz, eşleşme yoksa "".
func sirket_icerik(g: Dictionary) -> String:
	_sirket_kilit.lock()
	var ad := _sirket_icerik_kilitli(g)
	_sirket_kilit.unlock()
	return ad


func _sirket_icerik_kilitli(g: Dictionary) -> String:
	var id := String(g.get("id", ""))
	if id != "":
		for onek in oturum_sirket:
			if id.begins_with(String(onek)):
				return String(oturum_sirket[onek])
	# v9b: oturum başına KİLİT: ilk içerik eşleşmesi sonrası guncel_is/son istek yüzünden kat değişmez.
	# Yeniden çözülür: başlık değişirse ya da eşleme ayarı (imza) değişirse.
	var baslik := String(g.get("baslik", ""))
	var imza := _esleme_imzasi_kilitli()
	if id != "" and _kilit.has(id):
		var k: Dictionary = _kilit[id]
		if k["baslik"] == baslik and k["imza"] == imza:
			return String(k["ad"])
	var ad := sirket_bul(baslik, String(g.get("son_istek", "")) + " " + String(g.get("guncel_is", "")))
	if ad == "" and String(g.get("ilk_istek", "")) != "":
		ad = sirket_bul("", String(g["ilk_istek"]))
	if ad != "" and id != "":
		_kilit[id] = {"baslik": baslik, "imza": imza, "ad": ad}
	elif id != "":
		_kilit.erase(id)
	return ad


## Eşleme ayarlarının imzası (Puantaj önbelleği ve oturum kilidi bunun değişmesiyle yeniden çözülür).
func _esleme_imzasi() -> String:
	_sirket_kilit.lock()
	var imza := _esleme_imzasi_kilitli()
	_sirket_kilit.unlock()
	return imza


func _esleme_imzasi_kilitli() -> String:
	return str(sirketler.hash()) + "|" + str(ad_haritasi.hash()) + "|" + str(oturum_sirket.hash()) + "|e" + str(ESLEME_SURUM)


## v9b: kişisel/geçici klasör (gizli_klasorler desenleri, örn. "scratch-*"): cwd yol parçalarından biri uyarsa true.
func gizli_mi(proje: String) -> bool:
	var yol := proje.replace("\\", "/").trim_suffix("/")
	var kl := yol.to_lower()
	if kl == "/private/tmp" or kl.begins_with("/private/tmp/") or kl.begins_with("/var/folders/") or kl.begins_with("/private/var/folders/"):
		return true
	if kl.begins_with("-private-tmp-") or kl.begins_with("-var-folders-") or kl.begins_with("-private-var-folders-"):
		return true
	var parcalar := yol.split("/", false)
	for pat in gizli_klasorler:
		var p := String(pat)
		for part in parcalar:
			if String(part).matchn(p):
				return true
		if parcalar.size() == 1 and yol.matchn("*-" + p):   # transcript klasör adı ("C--...-scratch-workspaces-...")
			return true
	return false


## Metinde kelime başlangıcında anahtar kelime ara (ör. "v7" -> "v75" eşleşir, "env7" eşleşmez).
static func _kelime_var(metin: String, kw: String) -> bool:
	if kw == "":
		return false
	var bas := 0
	while true:
		var i := metin.find(kw, bas)
		if i < 0:
			return false
		if i == 0:
			return true
		var onceki := metin[i - 1]
		if not (onceki.to_lower() != onceki.to_upper() or onceki.is_valid_int()):
			return true
		bas = i + 1
	return false


## Şirket ataması: önce başlık, sonra ikincil metin (son istek + güncel iş). Eşleşme yoksa "".
func sirket_bul(baslik: String, ikincil: String) -> String:
	for metin in [baslik.to_lower(), ikincil.to_lower()]:
		if String(metin).strip_edges() == "":
			continue
		for sirket in sirketler:
			for kw in sirketler[sirket]:
				if _kelime_var(String(metin), String(kw).to_lower()):
					return String(sirket)
	return ""


static func _mudur_sirasi(a: Dictionary, b: Dictionary) -> bool:
	var oa := _durum_onceligi(a["state"])
	var ob := _durum_onceligi(b["state"])
	if oa != ob:
		return oa < ob
	return a["last_active"] > b["last_active"]


static func _durum_onceligi(s: String) -> int:
	return {"working": 0, "waiting": 1, "delegating": 2, "idle": 3, "away": 4}.get(s, 5)


## Worktree / alt klasör oturumlarını ana projeye bağlar.
func _proje_yolu(cwd: String, pdir: String) -> String:
	var p := cwd.replace("\\", "/")
	if p == "":
		return pdir
	var i := p.find("/.claude/worktrees/")
	if i >= 0:
		p = p.substr(0, i)
	return p.trim_suffix("/")


## cwd/proje yolundan kat adı: yolun parçaları sondan başa ad_haritasi'nda aranır (alt klasör: .../magic-sell/frontend -> MagicSell).
## Anahtar "/" içeriyorsa yol sonu eşleşmesi ("oyun/oyun"). Hiçbiri yoksa klasörün son adı.
func _kat_adi(proje: String) -> String:
	var yol := proje.replace("\\", "/").trim_suffix("/")
	var parcalar := yol.split("/", false)
	for e in range(parcalar.size(), 0, -1):
		var kesik := "/".join(parcalar.slice(0, e)).to_lower()
		for k in ad_haritasi:
			var kk := String(k).to_lower()
			if kk.find("/") >= 0:
				if kesik == kk or kesik.ends_with("/" + kk):
					return String(ad_haritasi[k])
			elif String(parcalar[e - 1]).to_lower() == kk:
				return String(ad_haritasi[k])
	if yol.find("/") < 0:   # transcript klasör adı ("C--Users-pc-oyun-pelus"): en uzun anahtar sonek eşleşmesi
		var en := ""
		var ad := ""
		for k in ad_haritasi:
			var kk2 := String(k).to_lower().replace("/", "-")
			if yol.to_lower().ends_with("-" + kk2) and kk2.length() > en.length():
				en = kk2
				ad = String(ad_haritasi[k])
		if ad != "":
			return ad
	return yol.get_file()


# ---------------------------------------------------------------- müdür (ana oturum)

func _mudur_oku(fyol: String, id: String, mt: float, simdi: float) -> Dictionary:
	var ozet: Dictionary
	var ob = _onbellek.get(fyol)
	var boyut := _boyut(fyol)
	if ob != null and ob["mtime"] == mt and ob["size"] == boyut:
		ozet = ob["veri"]
	else:
		ozet = _oturum_ozeti(_kuyruk_satirlari(fyol, KUYRUK_BAYT))
		if ozet.get("plan_eksik", false) and boyut > KUYRUK_BAYT:
			ozet = _oturum_ozeti(_kuyruk_satirlari(fyol, KUYRUK_BUYUK))
		_onbellek[fyol] = {"mtime": mt, "size": boyut, "veri": ozet}
	if not ozet.get("mesaj_var", false):
		return {}
	var isciler := _isciler_oku(fyol.get_basename() + "/subagents", simdi)
	# son hareket = son GERÇEK mesaj satırının (parentUuid'li user/assistant) zaman damgası. Dosya mtime'ı DEĞİL:
	# Claude oturumu açınca/arşivleyince meta satırları (cost-state, mode, bridge-session…) ekler ve mtime'ı ilerletir.
	var ts_son := float(ozet.get("son_ts", 0.0))
	var son_aktif := minf(ts_son if ts_son > 0.0 else mt, simdi)
	var calisan_isci := false
	for w in isciler:
		if w["state"] == "working":
			calisan_isci = true
	var yas := simdi - son_aktif
	# v9.2: müdürün kendi arka plan komutu (run_in_background) bildirimi gelmeden sürüyorsa çalışıyor sayılır (en çok ISCI_ARKA_ESKI)
	var arka_bekliyor: bool = bool(ozet.get("bekleyen_arka", false)) and simdi - float(ozet.get("bekleyen_arka_ts", 0.0)) < ISCI_ARKA_ESKI
	var durum := "idle"
	if bool(ozet.get("ask_bekliyor", false)) and yas < BEKLIYOR_PENCERESI:   # v9.3: seçenekli soru cevap bekliyor
		durum = "waiting"
	elif ozet["tur_bitti"]:
		if calisan_isci:
			durum = "delegating"
		elif yas < BEKLIYOR_PENCERESI and ozet.get("soru", false):
			durum = "waiting"
		elif arka_bekliyor:
			durum = "working"
		elif yas < MUDUR_BOSTA:
			durum = "idle"
		elif yas < MUDUR_ESKI:
			durum = "idle"
		else:
			durum = "away"
	else:
		if yas < CALISIYOR_ESIK or arka_bekliyor or (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI):   # uzun komut: transcript'e satır yazılmaz, yine de çalışıyor
			durum = "working"
		elif calisan_isci:
			durum = "delegating"
		elif yas < MUDUR_ESKI:
			durum = "idle"
		else:
			durum = "away"
	var baslik := String(ozet.get("baslik", ""))
	if baslik == "":
		baslik = _baslik_dosyasi(fyol.get_basename() + "/custom-title.json")
	if baslik == "":
		baslik = _kisalt(String(ozet.get("son_istek", "")), 48)
	if baslik == "":
		baslik = _kisalt(Yazi.duz(String(ozet.get("son_insan", ""))), 48)   # v9.6
	if baslik == "":
		baslik = id.substr(0, 8)
	var plan: Array = ozet.get("plan", [])
	var bitti := 0
	var simdiki := ""
	for p in plan:
		if p["status"] == "completed":
			bitti += 1
		elif p["status"] == "in_progress" and simdiki == "":
			simdiki = p["content"]
	baslik = Yazi.duz(baslik)
	# soru ve recap yalnız SON KULLANICI İSTEĞİNDEN SONRA geldilerse geçerlidir (_oturum_ozeti yeni istekte ikisini de sıfırlar)
	var soru_metni := Yazi.duz(String(ozet.get("soru_metni", "")))
	var metin_soru := String(ozet.get("son_tur_metin_soru", ""))
	if soru_metni == "" and metin_soru != "":
		soru_metni = metin_soru
	var recap_taze: bool = ozet.get("recap_taze", false)
	var recap := Yazi.duz(String(ozet.get("recap", ""))) if recap_taze else ""
	simdiki = Yazi.duz(simdiki)
	var surum_kaynak: Array = [String(ozet.get("son_istek", "")), soru_metni, recap]
	for p0 in plan:
		surum_kaynak.append(String(p0.get("content", "")))
	var surum := surum_bul(surum_kaynak, baslik)
	var son_tamam := ""
	for p1 in plan:
		if p1["status"] == "completed":
			son_tamam = Yazi.duz(String(p1["content"]))
	if durum in ["idle", "away"] and not isciler.is_empty():
		var taze_isciler: Array = []
		for w in isciler:
			var wyas := maxf(0.0, simdi - float(w.get("last_active", 0.0)))
			if String(w.get("state", "")) == "working" or (wyas <= 600.0 and float(w.get("last_active", 0.0)) >= son_aktif - 30.0):
				taze_isciler.append(w)
		isciler = taze_isciler
	var guncel := guncel_is_sec(soru_metni, simdiki, recap, son_tamam, baslik)
	return {
		"id": id, "title": baslik, "state": durum, "last_active": son_aktif,
		"plan": plan, "plan_done": bitti, "plan_total": plan.size(), "current_step": simdiki,
		"recap": recap, "last_text": Yazi.duz(String(ozet.get("son_metin", ""))),
		"soru": soru_metni, "secenekler": ozet.get("secenekler", []), "ask_bekliyor": bool(ozet.get("ask_bekliyor", false)), "guncel_is": guncel, "surum": surum, "last_tool": ozet.get("son_arac", ""),
		"tur_bitti": bool(ozet.get("tur_bitti", false)), "son_tur_kaynak": String(ozet.get("son_tur_kaynak", "insan")),
		"son_tur_wrapup": bool(ozet.get("son_tur_wrapup", false)), "son_tur_soru": Yazi.duz(String(ozet.get("son_tur_soru", ""))),
		"wrapup_kullanir": bool(ozet.get("wrapup_hic", false)), "son_tur_metin_soru": metin_soru,
		"bekleyen_arac": (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) or arka_bekliyor,
		"bekleyen_arac_ad": String(ozet.get("bekleyen_arac_ad", "")) if (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) else ("ArkaPlan" if arka_bekliyor else ""),
		"bekleyen_arac_ts": float(ozet.get("bekleyen_arac_ts", 0.0)) if (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) else float(ozet.get("bekleyen_arka_ts", 0.0)),
		"arka_plan": arka_bekliyor,
		"bekleme_bas": son_aktif if durum == "waiting" else 0.0,   # v10a: bekleme yaşı = şimdi - bekleme_bas
		"baglam": baglam_hesapla(int(ozet.get("baglam_token", 0)), baglam_ayar),
		"arac_say": int(ozet.get("arac_say", 0)), "arac_ts": ozet.get("arac_ts", []),
		"son_mesaj": Yazi.kisalt_sozcuk(Yazi.duz_satirli(String(ozet.get("son_tur_metin", ""))), SON_MESAJ_MAX - 1), "local_id": local_id_of(id),
		"active_skill": String(ozet.get("active_skill", "")), "skills": (ozet.get("skills", []) as Array).duplicate(),
		"workers": isciler, "_cwd": ozet.get("cwd", ""), "_son_istek": Yazi.duz(String(ozet.get("son_istek", ""))),
	}


## v10a: bağlam doluluğu. Token yoksa {} (özellik sessizce kapalı). seviye: normal | uyari | devir.
static func baglam_hesapla(token: int, ayar: Dictionary) -> Dictionary:
	if token <= 0:
		return {}
	var p := maxi(1, int(ayar.get("pencere", 1000000)))
	var sev := "normal"
	if token >= int(ayar.get("devir", 400000)):
		sev = "devir"
	elif token >= int(ayar.get("uyari", 300000)):
		sev = "uyari"
	return {"token": token, "pencere": p, "oran": clampf(float(token) / float(p), 0.0, 1.0), "seviye": sev}


## "Bu oturum şu an ne yapıyor" metni: 1) bekliyorsa soru 2) in_progress plan adımı 3) geçerli (son istekten sonraki) recap'in ilk cümlesi
## 4) son tamamlanan plan adımı ("Son: …") 5) başlık. Kullanıcının ham mesajı (last-prompt) ASLA kullanılmaz.
## Hepsi markdown/bağlantıdan arındırılır.
static func guncel_is_sec(soru: String, adim: String, recap: String, son_tamam: String, baslik: String) -> String:
	var s := Yazi.duz(soru)
	if s != "":
		return Yazi.kisalt_sozcuk(s, 160)
	s = Yazi.duz(adim)
	if s != "":
		return Yazi.kisalt_sozcuk(s, 160)
	s = Yazi.ilk_cumle(recap)
	if s != "":
		return s
	s = Yazi.duz(son_tamam)
	if s != "":
		return Dil.t("Son: ") + Yazi.kisalt_sozcuk(s, 150)
	return Yazi.duz(baslik)

## Planın son tamamlanan adımı (fikstür/eski veri için).
static func son_tamam_adim(plan: Array) -> String:
	var s := ""
	for p in plan:
		if String(p.get("status", "")) == "completed":
			s = String(p.get("content", ""))
	return s


## Satır listesinden oturum özeti çıkarır (saf fonksiyon; testler doğrudan çağırır).
static func _oturum_ozeti(satirlar: PackedStringArray) -> Dictionary:
	var o := {
		"mesaj_var": false, "tur_bitti": false, "son_ts": 0.0, "baslik": "", "son_istek": "",
		"plan": [], "recap": "", "son_metin": "", "cwd": "", "soru": false, "soru_metni": "", "secenekler": [], "ask_id": "", "ask_bekliyor": false, "recap_taze": false, "son_arac": "",
		"son_tur_kaynak": "insan", "son_tur_wrapup": false, "son_tur_soru": "", "wrapup_hic": false, "son_tur_metin": "", "son_tur_metin_soru": "", "bekleyen_arac": false, "bekleyen_arac_ad": "", "bekleyen_arac_ts": 0.0,
		"arac_say": 0, "arac_ts": [], "baglam_token": 0, "baglam_req": "", "baglam_ts": 0.0, "son_insan": "",
		"active_skill": "", "skills": [],
	}
	var son_bitis := -1.0
	var son_baslangic := -1.0
	var plan: Array = []
	var acik := {}   # tool_use kimliği -> {ad, ts}: sonucu henüz gelmemiş araçlar (uzun komut çalışıyor olabilir)
	for satir in satirlar:
		if satir.begins_with("{\"type\":\"custom-title\""):
			var d = JSON.parse_string(satir)
			if d is Dictionary:
				o["baslik"] = String(d.get("customTitle", ""))
			continue
		if satir.begins_with("{\"type\":\"agent-name\""):
			var d2 = JSON.parse_string(satir)
			if d2 is Dictionary and o["baslik"] == "":
				o["baslik"] = String(d2.get("agentName", ""))
			continue
		if satir.begins_with("{\"type\":\"last-prompt\""):
			var d3 = JSON.parse_string(satir)
			if d3 is Dictionary and d3.has("lastPrompt"):
				o["son_istek"] = String(d3["lastPrompt"])
			continue
		if not satir.begins_with("{\"parentUuid\""):
			continue
		var r = JSON.parse_string(satir)
		if not (r is Dictionary):
			continue
		if r.get("isSidechain", false):
			continue
		# task-notification (arka plan işçisi bitti): "attachment/queued_command" kaydı olarak gelir. İnsan isteği DEĞİL: ara tur başlatır.
		var att = r.get("attachment")
		if att is Dictionary:
			if String(att.get("type", "")) == "queued_command" and _gorev_mi(att.get("origin", r.get("origin")), String(att.get("prompt", ""))):
				var ts_a := iso_sn(String(r.get("timestamp", "")))
				if ts_a <= 0.0:
					ts_a = maxf(float(o["son_ts"]), son_bitis) + 0.001
				son_baslangic = maxf(son_baslangic, ts_a)
				o["son_tur_kaynak"] = "gorev"
				o["son_tur_wrapup"] = false
				o["son_tur_soru"] = ""
				o["son_tur_metin"] = ""
			continue
		var tip := String(r.get("type", ""))
		if tip != "user" and tip != "assistant":
			continue
		o["mesaj_var"] = true
		var ts := iso_sn(String(r.get("timestamp", "")))
		o["son_ts"] = maxf(o["son_ts"], ts)
		if r.has("cwd"):
			o["cwd"] = String(r["cwd"])
		var msg = r.get("message", {})
		if not (msg is Dictionary):
			continue
		var icerik = msg.get("content", "")
		if tip == "user":
			if icerik is Array and icerik.size() > 0 and icerik[0] is Dictionary \
					and icerik[0].get("type", "") == "tool_result":
				for kp in icerik:   # sonucu gelen araç artık beklemiyor
					if kp is Dictionary and kp.get("type", "") == "tool_result":
						acik.erase(String(kp.get("tool_use_id", "")))
						if String(o.get("ask_id", "")) != "" and String(kp.get("tool_use_id", "")) == String(o["ask_id"]):
							# v9.3: seçenekli soru cevaplandı -> artık bekleyen soru yok
							o["ask_id"] = ""
							o["soru"] = false
							o["soru_metni"] = ""
							o["secenekler"] = []
				continue
			var metin_u := ""
			if icerik is String:
				metin_u = icerik
			elif icerik is Array and icerik.size() > 0 and icerik[0] is Dictionary:
				metin_u = String(icerik[0].get("text", ""))
			son_baslangic = ts
			o["son_tur_wrapup"] = false
			o["son_tur_soru"] = ""
			o["son_tur_metin"] = ""
			if _gorev_mi(r.get("origin", msg.get("origin")), metin_u):
				o["son_tur_kaynak"] = "gorev"   # işçi bildirimi / alt ajan teslimi: insan isteği değil, ara tur
				continue
			o["son_tur_kaynak"] = "insan"
			if not metin_u.strip_edges().begins_with("<"):
				o["son_insan"] = metin_u   # v9.6: başlık kaydı (custom-title/last-prompt) olmayan oturumda yedek başlık
			acik.clear()
			o["soru"] = false
			o["soru_metni"] = ""
			o["secenekler"] = []
			o["ask_id"] = ""
			o["recap_taze"] = false
		else:
			if icerik is Array:
				for parca in icerik:
					if not (parca is Dictionary):
						continue
					var pt := String(parca.get("type", ""))
					if pt == "text":
						var t := String(parca.get("text", "")).strip_edges()
						if t != "":
							o["son_metin"] = _kisalt(t, 240)
							o["son_tur_metin"] = t
					elif pt == "tool_use":
						var an := String(parca.get("name", ""))
						var inp = parca.get("input", {})
						if an == "Skill" and inp is Dictionary:
							OturumAdaptor.skill_ekle(o, String(inp.get("skill", "")))
						elif OturumAdaptor.arac_norm(an) == "Read" and inp is Dictionary:
							var sk := OturumAdaptor.skill_yoldan(String(inp.get("file_path", inp.get("path", ""))))
							if sk != "":
								OturumAdaptor.skill_ekle(o, sk)
						var kimlik_t := String(parca.get("id", ""))
						if not (an.ends_with("__update_plan") or an.ends_with("__wrap_up")):
							if kimlik_t != "":
								acik[kimlik_t] = {"ad": an, "ts": ts}
						if not (an.ends_with("__update_plan") or an.ends_with("__wrap_up")):
							o["son_arac"] = an
							o["arac_say"] += 1   # v8: kuyruktan sayılan araç çağrısı + zaman damgaları (Yogunluk: son 120 sn)
							var at: Array = o["arac_ts"]
							at.append(ts)
							if at.size() > 80:
								at.pop_front()
						plan = _plan_uygula(plan, an, parca.get("input", {}), o)
						if an == "AskUserQuestion":   # v9.3: seçenekli soru; cevap (tool_result) gelene kadar "bekliyor"
							_ask_uygula(parca.get("input", {}), o)
							o["ask_id"] = kimlik_t
			# v10a: bağlam doluluğu = son asistan isteğinin girdi tokenları (input + cache_creation + cache_read).
			# Aynı requestId birden çok satıra bölünür (aynı usage tekrarlanır): yalnız yeni requestId sayılır; sentetik (0) atlanır.
			var us = msg.get("usage")
			if us is Dictionary:
				var rq := String(r.get("requestId", ""))
				var bt := int(us.get("input_tokens", 0)) + int(us.get("cache_creation_input_tokens", 0)) + int(us.get("cache_read_input_tokens", 0))
				if bt > 0 and (rq == "" or rq != String(o["baglam_req"]) or bt != int(o["baglam_token"])):
					o["baglam_token"] = bt
					o["baglam_req"] = rq
					o["baglam_ts"] = ts
			if String(msg.get("stop_reason", "")) == "end_turn":
				son_bitis = ts
	o["plan"] = plan
	if String(o["son_metin"]).ends_with("?"):
		o["soru"] = true
	o["tur_bitti"] = son_bitis >= 0.0 and son_bitis >= son_baslangic
	# wrap_up HİÇ kullanmayan oturum: tur "?" ile biten asistan metniyle kapandıysa o soru "bekliyor" sayılır (v7.1)
	# v9.6: wrap_up kullanan oturumda da İNSAN isteğine wrap_up'sız (düz metin) cevapla kapanan turda soru metni aranır (bildirim açığı)
	if o["tur_bitti"] and (not o["wrapup_hic"] or (String(o["son_tur_kaynak"]) == "insan" and not o["son_tur_wrapup"])):
		o["son_tur_metin_soru"] = metin_sorusu(String(o["son_tur_metin"]))
	o["ask_bekliyor"] = String(o.get("ask_id", "")) != "" and acik.has(String(o["ask_id"]))
	if o["ask_bekliyor"]:
		acik.erase(String(o["ask_id"]))   # soru bekleyen araç (uzun komut) sayılmaz
	o["bekleyen_arac"] = not acik.is_empty()
	var en_son := 0.0
	for k in acik:
		if float(acik[k]["ts"]) >= en_son:
			en_son = float(acik[k]["ts"])
			o["bekleyen_arac_ad"] = String(acik[k]["ad"])
	o["bekleyen_arac_ts"] = en_son
	var arka := _arka_gorevler(satirlar)   # v9.2: müdürün kendi arka plan komutları (run_in_background / Monitor)
	o["bekleyen_arka"] = not arka.is_empty()
	var arka_son := 0.0
	for k in arka:
		arka_son = maxf(arka_son, float(arka[k]))
	o["bekleyen_arka_ts"] = arka_son
	return o


## v9.3: wrap_up düğmelerinin kısa etiketleri (uygulama eylemleri uygulamadaki İngilizce adıyla; kullanıcı çeviri istemedi).
const EYLEM_AD := {"commit": "Commit", "create_pr": "Create PR", "merge": "Merge", "fix_ci": "Fix CI", "address_comments": "Address comments",
	"resolve_conflicts": "Resolve conflicts", "verify": "Verify", "archive": "Archive", "new_session": "New session"}
static func secenek_etiketleri(actions) -> Array:
	var out: Array = []
	if not (actions is Array):
		return out
	for a in actions:
		if not (a is Dictionary):
			continue
		var et := String(a.get("label", "")).strip_edges()
		var ey := String(a.get("action", ""))
		if ey != "" and EYLEM_AD.has(ey):
			et = String(EYLEM_AD[ey])
		if et != "" and not (et in out):
			out.append(Yazi.duz(et))
	return out

## v9.3: AskUserQuestion -> ilk soru + seçenek etiketleri (birden çok soru varsa "+N soru").
static func _ask_uygula(girdi, o: Dictionary) -> void:
	if not (girdi is Dictionary) or not (girdi.get("questions") is Array) or (girdi["questions"] as Array).is_empty():
		return
	var qs: Array = girdi["questions"]
	var q0 = qs[0]
	if not (q0 is Dictionary):
		return
	var metin := String(q0.get("question", ""))
	if qs.size() > 1:
		metin += " (+%d soru)" % (qs.size() - 1)
	o["soru_metni"] = metin
	o["soru"] = true
	var sec: Array = []
	for op in q0.get("options", []):
		if op is Dictionary and String(op.get("label", "")) != "":
			sec.append(Yazi.duz(String(op["label"])))
	o["secenekler"] = sec


## Masaüstü uygulamasının görev listesi araçlarını (update_plan / wrap_up) taklit eder.
static func _plan_uygula(plan: Array, ad: String, girdi, o: Dictionary) -> Array:
	if not (girdi is Dictionary):
		return plan
	if ad.ends_with("__wrap_up"):
		o["recap"] = String(girdi.get("recap", ""))
		o["recap_taze"] = true
		o["soru_metni"] = String(girdi.get("ask", ""))
		o["secenekler"] = secenek_etiketleri(girdi.get("actions", [])) if String(girdi.get("ask", "")) != "" else []
		o["son_tur_wrapup"] = true
		o["wrapup_hic"] = true
		o["son_tur_soru"] = String(girdi.get("ask", "")) if String(girdi.get("ask", "")) != "" else ("Karar bekliyor" if girdi.get("blocked", false) else "")
		if String(girdi.get("ask", "")) != "" or girdi.get("blocked", false):
			o["soru"] = true
		for p in plan:
			p["status"] = "completed"
		return plan
	if not ad.ends_with("__update_plan"):
		return plan
	if not (girdi.get("items") is Array) and plan.is_empty():
		o["plan_eksik"] = true  # yalnız advance/done görüldü; listenin kendisi daha geride
	if girdi.get("items") is Array:
		o["plan_eksik"] = false
		var yeni: Array = []
		for it in girdi["items"]:
			if it is Dictionary:
				yeni.append({"content": String(it.get("content", "")), "status": String(it.get("status", "pending"))})
		return yeni
	if girdi.get("done") is Array:
		for n in girdi["done"]:
			var i := int(n) - 1
			if i >= 0 and i < plan.size():
				plan[i]["status"] = "completed"
	if girdi.get("advance", false):
		var sonraki := false
		for p in plan:
			if p["status"] == "in_progress":
				p["status"] = "completed"
				sonraki = true
			elif sonraki and p["status"] == "pending":
				p["status"] = "in_progress"
				break
	if girdi.has("start"):
		var s := int(girdi["start"]) - 1
		for i in plan.size():
			if plan[i]["status"] == "in_progress" and i != s:
				plan[i]["status"] = "completed"
		if s >= 0 and s < plan.size():
			plan[s]["status"] = "in_progress"
	return plan


# ---------------------------------------------------------------- işçiler (subagent)

func _isciler_oku(sdir: String, simdi: float) -> Array:
	var sonuc: Array = []
	var da := DirAccess.open(sdir)
	if da == null:
		return sonuc
	for f in da.get_files():
		if not (f.begins_with("agent-") and f.ends_with(".meta.json")):
			continue
		var jyol := sdir + "/" + f.trim_suffix(".meta.json") + ".jsonl"
		if not FileAccess.file_exists(jyol):
			continue
		var mt := float(FileAccess.get_modified_time(jyol))
		if simdi - mt > ISCI_ARKA_ESKI:   # mtime yalnız ön eleme/önbellek içindir (gerçek zaman damgası ondan eski olamaz); meta okunmadan elenir (hız)
			continue
		var meta = JSON.parse_string(FileAccess.get_file_as_string(sdir + "/" + f))
		if not (meta is Dictionary):
			continue
		var bitti: bool = meta.get("finished", false) == true
		var ob = _onbellek.get(jyol)
		var ozet: Dictionary
		var boyut := _boyut(jyol)
		if ob != null and ob["mtime"] == mt and ob["size"] == boyut:
			ozet = ob["veri"]
		else:
			ozet = _isci_ozeti(jyol)
			_onbellek[jyol] = {"mtime": mt, "size": boyut, "veri": ozet}
		# son hareket = son GERÇEK mesaj satırının zaman damgası (meta satırları dosya mtime'ını ilerletir)
		var ts_son := float(ozet.get("son_ts", 0.0))
		var son := minf(ts_son if ts_son > 0.0 else mt, simdi)
		var yas := simdi - son
		var arac_bekliyor: bool = bool(ozet.get("bekleyen_arac", false)) and yas < ISCI_ARAC_ESKI
		var arka_bekliyor: bool = bool(ozet.get("bekleyen_arka", false)) and yas < ISCI_ARKA_ESKI
		if yas > ISCI_PENCERESI and not (arka_bekliyor and not bitti):
			continue
		# v9c: transcript'e satır yazılmayan uzun komut / arka plan görevi sırasında işçi stale DEĞİL, çalışıyor (ana oturumdaki bekleyen_arac kuralının işçi karşılığı)
		var durum := "done" if bitti else ("working" if (yas < ISCI_UYUKLUYOR or arac_bekliyor or arka_bekliyor) else "stale")
		sonuc.append({
			"id": f.trim_prefix("agent-").trim_suffix(".meta.json"),
			"type": String(meta.get("agentType", "general-purpose")),
			"desc": String(meta.get("description", "")),
			"model": model_kisa(String(meta.get("model", ""))),
			"state": durum,
			"started": ozet.get("baslangic", mt),
			"last_active": son,
			"tool_count": ozet.get("arac_sayisi", 0),
			"last_tool": ozet.get("son_arac", ""),
			"active_skill": String(ozet.get("active_skill", "")),
			"skills": (ozet.get("skills", []) as Array).duplicate(),
			"bekleyen": "arka" if arka_bekliyor else ("arac" if arac_bekliyor else ""),
		})
	sonuc.sort_custom(func(a, b):
		var ca := 0 if a["state"] == "working" else 1
		var cb := 0 if b["state"] == "working" else 1
		if ca != cb:
			return ca < cb
		return a["last_active"] > b["last_active"])
	return sonuc.slice(0, MAX_ISCI)


func _isci_ozeti(jyol: String) -> Dictionary:
	var o := {"baslangic": 0.0, "arac_sayisi": 0, "son_arac": "", "son_ts": 0.0, "bekleyen_arac": false, "bekleyen_arka": false, "active_skill": "", "skills": []}
	var f := FileAccess.open(jyol, FileAccess.READ)
	if f == null:
		return o
	var ilk := f.get_line()
	f.close()
	var d = JSON.parse_string(ilk)
	if d is Dictionary:
		o["baslangic"] = iso_sn(String(d.get("timestamp", "")))
	var satirlar := _kuyruk_satirlari(jyol, KUYRUK_BAYT)
	for i in range(satirlar.size() - 1, -1, -1):   # son GERÇEK mesaj satırının zaman damgası
		if satirlar[i].begins_with("{\"parentUuid\""):
			var rs = JSON.parse_string(satirlar[i])
			if rs is Dictionary and String(rs.get("type", "")) in ["user", "assistant"]:
				o["son_ts"] = iso_sn(String(rs.get("timestamp", "")))
				break
	_isci_bekleyen(satirlar, o)
	for satir in satirlar:
		if satir.find("\"tool_use\"") < 0 or not satir.begins_with("{\"parentUuid\""):
			continue
		var r = JSON.parse_string(satir)
		if not (r is Dictionary) or r.get("type", "") != "assistant":
			continue
		var icerik = r.get("message", {}).get("content", [])
		if icerik is Array:
			for p in icerik:
				if p is Dictionary and p.get("type", "") == "tool_use":
					var pan := String(p.get("name", ""))
					var pinp = p.get("input", {})
					if pan == "Skill" and pinp is Dictionary:
						OturumAdaptor.skill_ekle(o, String(pinp.get("skill", "")))
					elif OturumAdaptor.arac_norm(pan) == "Read" and pinp is Dictionary:
						var psk := OturumAdaptor.skill_yoldan(String(pinp.get("file_path", pinp.get("path", ""))))
						if psk != "":
							OturumAdaptor.skill_ekle(o, psk)
					o["arac_sayisi"] += 1
					o["son_arac"] = pan
	return o


## v9.2: ana oturumda başlatılıp <task-notification> bildirimi gelmemiş arka plan görevleri {id: başlangıç ts}.
## Başlatma: tool_result "...running in background with ID: X" / "...moved to the background (ID: X)". Kapanış: <task-id>X</task-id> geçen herhangi bir satır.
## Ajan (Agent) görevleri burada sayılmaz: onlar işçi olarak ayrıca izlenir ("Async agent launched" metni bu kalıba uymaz).
static func _arka_gorevler(satirlar: PackedStringArray) -> Dictionary:
	var arka := {}
	var idrx := RegEx.new()
	idrx.compile("(?:with ID: |\\(ID: )([A-Za-z0-9]+)")
	var tidrx := RegEx.new()
	tidrx.compile("<task-id>([A-Za-z0-9]+)</task-id>")
	var son_wrap := 0.0   # v9.4.4: müdür bu andan sonra "iş bitti" dedi; ondan ÖNCE başlamış arka plan işi artık beklenmiyor (unutulan dev sunucusu vb.)   # dil: yok
	for satir in satirlar:
		if satir.find("<task-id>") >= 0:
			for m in tidrx.search_all(satir):
				arka.erase(m.get_string(1))
		if satir.find("__wrap_up\"") >= 0 and satir.begins_with("{\"parentUuid\"") and satir.find("\"isSidechain\":true") < 0:
			var rw = JSON.parse_string(satir)
			if rw is Dictionary and String(rw.get("type", "")) == "assistant":
				son_wrap = maxf(son_wrap, iso_sn(String(rw.get("timestamp", ""))))
		if not satir.begins_with("{\"parentUuid\"") or satir.find("\"tool_result\"") < 0:
			continue
		if satir.find("in background") < 0 and satir.find("to the background") < 0:
			continue
		var r = JSON.parse_string(satir)
		if not (r is Dictionary) or r.get("isSidechain", false):
			continue
		var msg = r.get("message", {})
		var icerik = msg.get("content", []) if msg is Dictionary else []
		if not (icerik is Array):
			continue
		for p in icerik:
			if p is Dictionary and String(p.get("type", "")) == "tool_result":
				# Yalnız aracın KENDİ bildirimi: metin bu kalıpla BAŞLAMALI (grep/cat çıktısında alıntılanan başka transcript satırları sayılmaz)
				var c = p.get("content", "")
				var metin := ""
				if c is String:
					metin = c
				elif c is Array and c.size() > 0 and c[0] is Dictionary:
					metin = String(c[0].get("text", ""))
				metin = metin.strip_edges()
				if metin.begins_with("Command running in background") or metin.begins_with("Command was moved to the background"):
					var m2 := idrx.search(metin.substr(0, 120))
					if m2 != null:
						arka[m2.get_string(1)] = iso_sn(String(r.get("timestamp", "")))
	if son_wrap > 0.0:
		for k in arka.keys():
			if float(arka[k]) < son_wrap:
				arka.erase(k)
	return arka


## v9c: işçi kuyruğunda (a) sonucu gelmemiş tool_use ("bekleyen_arac") ve (b) başlatılıp bildirimi gelmemiş arka plan görevi ("bekleyen_arka") var mı.
## (b): tool_result "...running in background with ID: X" / "...moved to the background (ID: X)"; kapanış = <task-notification><task-id>X</task-id>.
## Gerçek vaka: işçi arka plan koşusu başlatıp end_turn yazar, 1-3 saat satır yazmaz; Claude "1 subagent working" der.
static func _isci_bekleyen(satirlar: PackedStringArray, o: Dictionary) -> void:
	var acik := {}
	var arka := {}
	var idrx := RegEx.new()
	idrx.compile("(?:with ID: |\\(ID: )([A-Za-z0-9]+)")
	var tidrx := RegEx.new()
	tidrx.compile("<task-id>([A-Za-z0-9]+)</task-id>")
	for satir in satirlar:
		if not satir.begins_with("{\"parentUuid\""):
			continue
		var tid := satir.find("<task-id>") >= 0
		var tur := satir.find("\"tool_use\"") >= 0
		var sonuc := satir.find("\"tool_result\"") >= 0
		if not (tid or tur or sonuc):
			continue
		if tid:
			for m in tidrx.search_all(satir):
				arka.erase(m.get_string(1))
		var r = JSON.parse_string(satir)
		if not (r is Dictionary):
			continue
		var msg = r.get("message", {})
		var icerik = msg.get("content", []) if msg is Dictionary else []
		if not (icerik is Array):
			continue
		for p in icerik:
			if not (p is Dictionary):
				continue
			var pt := String(p.get("type", ""))
			if pt == "tool_use":
				acik[String(p.get("id", ""))] = true
			elif pt == "tool_result":
				acik.erase(String(p.get("tool_use_id", "")))
				var metin := JSON.stringify(p.get("content", ""))
				if metin.find("in background") >= 0 or metin.find("to the background") >= 0:
					var m2 := idrx.search(metin)
					if m2 != null:
						arka[m2.get_string(1)] = true
	acik.erase("")
	o["bekleyen_arac"] = not acik.is_empty()
	o["bekleyen_arka"] = not arka.is_empty()


# ---------------------------------------------------------------- yardımcılar

static func model_kisa(m: String) -> String:
	m = m.to_lower()
	for k in ["opus", "sonnet", "haiku", "fable"]:
		if m.find(k) >= 0:
			return k
	return ""


## "2026-11-24T22:02:15.289Z" -> unix sn (UTC)
static func iso_sn(s: String) -> float:
	if s.length() < 19:
		return 0.0
	var temel := s.substr(0, 19)
	var kesir := 0.0
	if s.length() > 20 and s[19] == ".":
		kesir = float("0." + s.substr(20).trim_suffix("Z").get_slice("+", 0))
	return float(Time.get_unix_time_from_datetime_string(temel)) + kesir


## Metin "?" ile bitiyorsa son soru cümlesini döndürür (markdown temizlenmiş, ≤160), yoksa "".
static func metin_sorusu(t: String) -> String:
	t = t.strip_edges()
	while t.ends_with("*") or t.ends_with("`") or t.ends_with("_"):
		t = t.substr(0, t.length() - 1).strip_edges()
	if not t.ends_with("?"):
		return ""
	var satirlar := t.split("
", false)
	var son := Yazi.duz(String(satirlar[satirlar.size() - 1]))
	var bas := 0
	for ayrac in [". ", "! ", "? ", ": "]:
		var i := son.rfind(ayrac, son.length() - 2)
		if i >= 0:
			bas = maxi(bas, i + 2)
	son = son.substr(bas).strip_edges()
	return _kisalt(son, 160)


static func _kisalt(s: String, n: int) -> String:
	s = s.replace("\n", " ").strip_edges()
	return s if s.length() <= n else s.substr(0, n - 1) + "…"


func _baslik_dosyasi(yol: String) -> String:
	if not FileAccess.file_exists(yol):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
	return String(d.get("customTitle", "")) if d is Dictionary else ""


func _boyut(yol: String) -> int:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return -1
	var n := f.get_length()
	f.close()
	return n


## Dosyanın son `bayt` kadarını tam satırlar olarak döndürür (yarım ilk satır atılır).
static func _kuyruk_satirlari(yol: String, bayt: int) -> PackedStringArray:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var n := f.get_length()
	var bas := maxi(0, n - bayt)
	f.seek(bas)
	var buf := f.get_buffer(n - bas)
	f.close()
	if bas > 0:
		var nl := buf.find(10)
		if nl < 0:
			return PackedStringArray()
		buf = buf.slice(nl + 1)
	return buf.get_string_from_utf8().split("\n", false)


static var _surum_rx: RegEx = null

## Metinlerdeki "v\d+" değerlerinin EN BÜYÜĞÜ ("v78"). Başlıktaki sürüm yalnız başka hiçbir yerde yoksa kullanılır.
static func surum_bul(metinler: Array, baslik: String) -> String:
	if _surum_rx == null:
		_surum_rx = RegEx.new()
		_surum_rx.compile("(?<![A-Za-z0-9])[vV]([0-9]+)(?![0-9])(?![.][0-9])")
	for kaynak in [metinler, [baslik]]:
		var en := -1
		for t in kaynak:
			for r in _surum_rx.search_all(String(t)):
				var n := int(r.get_string(1))
				if n >= 1:   # "v0" sürüm sayılmaz
					en = maxi(en, n)
		if en >= 0:
			return "v%d" % en
	return ""


## Turu insan değil görev/işçi başlattıysa true: origin.kind task-notification ya da peer (alt ajan teslimi) ya da metin <task-notification> ile başlıyor.
static func _gorev_mi(origin, metin: String) -> bool:
	if origin is Dictionary:
		var k := String(origin.get("kind", ""))
		if k == "task-notification" or k == "peer":
			return true
	var m := metin.strip_edges()
	return m.begins_with("<task-notification>") or m.begins_with("Another Claude session sent a message")


# ---------------------------------------------------------------- v9.2 A1: otomatik proje adı
## Her şirketin proje klasöründen (ProjeKimlik) ad okunur; kurala uyuyorsa şirket yeniden adlandırılır (liste anahtarları, ayar yapıları,
## kullanıcı katmanı: müdür adı / havuz / mudur_kat). Klasör: ayarlarda proje_klasoru[şirket], yoksa oturumların en sık cwd'si
## (en az %70 pay; birden çok proje klasörlü ya da birden çok kat_adlari anahtarlı şirketler — Serbest Masa, Başka, Ortak Ofis — otomatik adlandırılmaz).
## Grup ana şirketleri ve ad_sabit listesindekiler hariç.
func _kimlik_uygula(liste: Dictionary, alt_ana: Dictionary) -> void:
	son_yeniden = []
	for ad in liste.keys():
		var yeni := _kimlik_adi(String(ad), liste[ad])
		if yeni == "" or liste.has(yeni):
			continue
		_yeniden_adlandir(String(ad), yeni)
		son_yeniden.append([String(ad), yeni])
		# liste anahtarı + oturum işareti (sıra korunur)
		var kopya: Dictionary = {}
		for k in liste:
			kopya[yeni if String(k) == String(ad) else k] = liste[k]
		liste.clear()
		liste.merge(kopya)
		for o in liste[yeni]:
			o["_ad"] = yeni
	# v9.6: kullanıcının elle verdiği adlar (otomatik adın da üstünde; zincir: eski -> otomatik -> elle)
	for ad in liste.keys():
		var el := String(kat_ad_elle.get(String(ad), ""))
		if el == "" or el == String(ad) or liste.has(el):
			continue
		_yeniden_adlandir(String(ad), el)
		son_yeniden.append([String(ad), el])
		var kopya2: Dictionary = {}
		for k in liste:
			kopya2[el if String(k) == String(ad) else k] = liste[k]
		liste.clear()
		liste.merge(kopya2)
		for o in liste[el]:
			o["_ad"] = el
	if not son_yeniden.is_empty():
		alt_ana.clear()
		for ana in gruplar:
			for alt in gruplar[ana]:
				alt_ana[String(alt)] = String(ana)


## Şirketin otomatik adı ("" = değişiklik yok).
func _kimlik_adi(ad: String, oturumlar: Array) -> String:
	if ad in ad_sabit or ad == GIZLI_AD or kat_ad_elle.has(ad) or ad in kat_ad_elle.values() or ad in oturum_sirket.values():   # v9.6: elle adlandırılan ya da elle oturum taşınan kat otomatik adlandırılmaz
		return ""
	var klasor := proje_klasoru_bul(ad, oturumlar, true)
	if klasor == "":
		return ""
	var bul := ProjeKimlik.ad_oku(klasor)
	var b := String(bul["ad"])
	return b if ProjeKimlik.ad_uygun(b, ad) else ""


## Şirketin proje klasörü ("" = belirsiz): ayarlarda proje_klasoru, yoksa oturumların en sık cwd'si (en az %70 pay; grup ana şirketleri ve
## `siki` (otomatik adlandırma): birden çok kat_adlari anahtarlı şirketler de belirsiz sayılır). Logo/maket de aynı klasörü kullanır (kat["klasor"]).
func proje_klasoru_bul(ad: String, oturumlar: Array, siki := false) -> String:
	if proje_klasoru.has(ad):
		return String(proje_klasoru[ad])
	if gruplar.has(ad):
		return ""
	var sayim: Dictionary = {}
	for o in oturumlar:
		var p := String(o["proje"])
		sayim[p] = int(sayim.get(p, 0)) + 1
	var en := ""
	var en_n := 0
	for p in sayim:
		if int(sayim[p]) > en_n:
			en = String(p)
			en_n = int(sayim[p])
	if en == "" or float(en_n) / float(maxi(oturumlar.size(), 1)) < 0.7:
		return ""
	var anahtar := 0
	for k in ad_haritasi:
		if String(ad_haritasi[k]) == ad:
			anahtar += 1
	return "" if (siki and anahtar > 1) else en


## Ayar yapılarında eski şirket adını yeni adla değiştirir (okuyucu içi); kullanıcı katmanı (Isimler) ayrıca taşınır.
func _yeniden_adlandir(eski: String, yeni: String) -> void:
	_sirket_kilit.lock()
	dinamik_adlar[eski] = yeni
	for k in ad_haritasi.keys():
		if String(ad_haritasi[k]) == eski:
			ad_haritasi[k] = yeni
	if sirketler.has(eski):
		var kopya: Dictionary = {}
		for k in sirketler:
			if String(k) == eski:
				var kw: Array = (sirketler[k] as Array).duplicate()
				for ek in [eski.to_lower(), yeni.to_lower()]:
					if not (ek in kw):
						kw.append(ek)
				kopya[yeni] = kw
			else:
				kopya[k] = sirketler[k]
		sirketler = kopya
	for k in oturum_sirket.keys():
		if String(oturum_sirket[k]) == eski:
			oturum_sirket[k] = yeni
	if proje_klasoru.has(eski):
		proje_klasoru[yeni] = proje_klasoru[eski]
		proje_klasoru.erase(eski)
	for ana in gruplar.keys():
		var alt: Array = (gruplar[ana] as Array).duplicate()
		for i in alt.size():
			if String(alt[i]) == eski:
				alt[i] = yeni
		gruplar[ana] = alt
	_kilit.clear()
	Isimler.tasi(eski, yeni)
	_sirket_kilit.unlock()


# ---------------------------------------------------------------- v9.4: Claude uygulaması oturum eşlemesi (SALT OKU)
## Claude masaüstü uygulaması oturumları `<claude_data_kok>/*/claude-code-sessions/*/*/local_*.json` dosyalarında tutar.
## Her dosyada `sessionId` (local_<uuid>), `cliSessionId` ve (varsa, dosyanın sonuna doğru) `lastAssistantCliSessionId` vardır.
## Transcript dosya adı (= müdür `id`) cli kimliklerinden biridir -> `local_id`. Dosya adı+mtime ile önbelleklenir, en sık 60 sn'de bir taranır.
const LOCAL_TARAMA_SN := 60.0
const LOCAL_BAS_BAYT := 8192
const LOCAL_SON_BAYT := 65536
const SON_MESAJ_MAX := 1500
var claude_data_kok := ""               # boşsa OFIS_CLAUDE_DATA ya da %LOCALAPPDATA%/Claude-Data
var _local_onb: Dictionary = {}         # dosya yolu -> {mt, local, cli:[...]}
var _local_harita: Dictionary = {}      # cli kimliği -> local_ kimliği
var _local_son_ms := -1000000
var local_tarama_say := 0               # test: kaç kez gerçekten dizin tarandı


func _claude_data_yolu() -> String:
	if claude_data_kok != "":
		return claude_data_kok
	var e := OS.get_environment("OFIS_CLAUDE_DATA")
	if e != "":
		return e.replace("\\", "/")
	return PlatformYol.claude_data_kok()   # Windows %LOCALAPPDATA%/Claude-Data · macOS ~/Library/Application Support/Claude


## Dosya içeriğinden (metin) ilk `"anahtar":"değer"` değeri; yoksa "".
static func _json_deger(s: String, anahtar: String, sondan := false) -> String:
	var k := "\"%s\":\"" % anahtar
	var i := s.rfind(k) if sondan else s.find(k)
	if i < 0:
		return ""
	i += k.length()
	var j := s.find("\"", i)
	return s.substr(i, j - i) if j > i else ""


func _local_dosya_oku(yol: String, mt: float) -> Dictionary:
	var f := FileAccess.open(yol, FileAccess.READ)
	if f == null:
		return {}
	var n := f.get_length()
	var bas := f.get_buffer(mini(n, LOCAL_BAS_BAYT)).get_string_from_ascii()
	var loc := _json_deger(bas, "sessionId")
	var cli: Array = []
	var c1 := _json_deger(bas, "cliSessionId")
	if c1 != "":
		cli.append(c1)
	var tail := bas
	if n > LOCAL_BAS_BAYT:
		f.seek(maxi(LOCAL_BAS_BAYT, n - LOCAL_SON_BAYT))
		tail = f.get_buffer(mini(n - f.get_position(), LOCAL_SON_BAYT)).get_string_from_ascii()
	f.close()
	var c2 := _json_deger(tail, "lastAssistantCliSessionId", true)
	if c2 == "":
		c2 = _json_deger(bas, "lastAssistantCliSessionId")
	if c2 != "" and not (c2 in cli):
		cli.append(c2)
	if not loc.begins_with("local_") or cli.is_empty():
		return {}
	return {"mt": mt, "local": loc, "cli": cli}


## Dizini tarar (en sık LOCAL_TARAMA_SN'de bir; zorla = test). Yeni/değişen dosyalar okunur, kalanlar önbellekten gelir.
func local_tara(zorla := false) -> void:
	var simdi := Time.get_ticks_msec()
	if not zorla and simdi - _local_son_ms < int(LOCAL_TARAMA_SN * 1000.0):
		return
	_local_son_ms = simdi
	var kokd := _claude_data_yolu()
	if kokd == "" or not DirAccess.dir_exists_absolute(kokd):
		_local_harita.clear()
		return
	local_tarama_say += 1
	var gorulen := {}
	var cs_liste: Array[String] = [kokd + "/claude-code-sessions"]   # macOS: kökün hemen altında
	for a in DirAccess.get_directories_at(kokd):
		cs_liste.append(kokd + "/" + a + "/claude-code-sessions")       # Windows: Claude-Data/claude_<profil>/
	for cs in cs_liste:
		if not DirAccess.dir_exists_absolute(cs):
			continue
		for b in DirAccess.get_directories_at(cs):
			for c in DirAccess.get_directories_at(cs + "/" + b):
				var dyol := cs + "/" + b + "/" + c
				for fn in DirAccess.get_files_at(dyol):
					if not (fn.begins_with("local_") and fn.ends_with(".json")):
						continue
					var yol := dyol + "/" + fn
					gorulen[yol] = true
					var mt := float(FileAccess.get_modified_time(yol))
					var ob = _local_onb.get(yol)
					if ob != null and float(ob.get("mt", -1.0)) == mt:
						continue
					_local_onb[yol] = _local_dosya_oku(yol, mt)
	for yol in _local_onb.keys():
		if not gorulen.has(yol):
			_local_onb.erase(yol)
	_local_harita.clear()
	for yol in _local_onb:
		var d: Dictionary = _local_onb[yol]
		for c in d.get("cli", []):
			_local_harita[String(c)] = String(d["local"])


## Transcript (cli) kimliği -> Claude uygulamasındaki `local_<uuid>`; bulunamazsa "".
func local_id_of(cli_id: String) -> String:
	return String(_local_harita.get(cli_id, ""))
