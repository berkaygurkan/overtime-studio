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
# v10.4 D2: okuyucu sağlığı (tara()["saglik"]). Eşikler: uyari = kanarya düştü VEYA (satir >= SAGLIK_MIN ve oran aşıldı)
const SAGLIK_KANARYA_MIN := 50          # bu kadar satır incelenmeden kanarya düşmez
const SAGLIK_MIN := 200                 # oran eşikleri bu kadar satırdan sonra geçerli
const SAGLIK_BOZUK_ORAN := 0.02
const SAGLIK_BILINMEYEN_ORAN := 0.25    # yeni meta türleri sık gelir: bilinmeyen tek başına düşük ağırlık
const BILINEN_TUR := ["assistant", "user", "api-request", "api-request-blob", "api-request-shape", "custom-title", "last-prompt",   # dil: yok
	"atis-latch", "agent-name", "attachment", "queue-operation", "mode", "bridge-session", "pr-link", "system", "tools-used",
	"file-history-snapshot", "file-history-delta", "relocated", "frame-link", "isolation-latch", "cost-state",
	"artifact-autoreact-ledger", "artifact-comment-monitor"]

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
var serit_etiketleri: Dictionary = {}   # v10.2: elle şerit etiketi {local_id: "Etiket"} (kullanıcı katmanı; serit_kaydet)
var _saglik_top: Dictionary = {}       # v10.4 D2: bu tara() turunda toplanan sağlık sayaçları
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
	serit_etiketleri = {}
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
		var d = _json(FileAccess.get_file_as_string(yol))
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
		if d is Dictionary and d.get("serit_etiketleri") is Dictionary:   # v10.2: {local_id: "Etiket"} (boş = kayıt yok)
			for k in d["serit_etiketleri"]:
				var e := String(d["serit_etiketleri"][k]).strip_edges()
				if e == "":
					serit_etiketleri.erase(String(k))
				else:
					serit_etiketleri[String(k)] = e
		if d is Dictionary and d.get("oturum_sirket") is Dictionary:
			for k in d["oturum_sirket"]:
				oturum_sirket[String(k)] = String(d["oturum_sirket"][k])


func tara(simdi: float = -1.0) -> Dictionary:
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	var oturumlar := ham_oturumlar(simdi)
	if son_hata != "":
		return {"now": simdi, "floors": [], "error": son_hata}
	var katlar := katlari_kur(oturumlar, simdi)
	zincir_uygula(katlar)
	return {"now": simdi, "floors": katlar, "saglik": saglik_sonuc(_saglik_top)}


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
	_saglik_top = {}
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
			oturumlar.append({"m": m, "proje": _proje_yolu(_s(m.get("_cwd", "")), pdir), "mt": mt, "ilk": _ilk_istek(fyol)})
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
	# v10.4: sığmayan son satır yarım; UTF-8 çok baytlı karakterin ortasında kesilip "Missing … continuation byte" basmasın diye
	# son satır sonundan sonrası çözülmez. Sayım eskisiyle aynı (yarım parça boşsa son tam satır da düşer).
	var kes := buf.size()
	if n > ILK_BAYT:
		kes = buf.rfind(10) + 1
	var satirlar := buf.slice(0, kes).get_string_from_utf8().split("\n", false)
	var say := satirlar.size()
	if n > ILK_BAYT and kes == buf.size():
		say -= 1
	var sonuc := ""
	for i in say:
		var s: String = satirlar[i]
		if not s.begins_with("{\"parentUuid\"") or s.substr(0, 400).find("\"type\":\"user\"") < 0:
			continue
		var r = _json(s)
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
			if _s(ic[0].get("type", "")) == "tool_result":
				continue
			t = _s(ic[0].get("text", ""))
		t = t.strip_edges()
		if t == "" or t.begins_with("<") or t.begins_with("Caveat:") or t.begins_with("[Request interrupted") or _gorev_mi(r.get("origin", msg.get("origin", r.get("turnOrigin"))), t):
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
			if ust != o["proje"] and _s(o["proje"]).to_lower().begins_with(ust_metin.to_lower() + "/"):
				o["proje"] = ust
				break
	# şirket ataması
	var alt_ana: Dictionary = {}   # alt proje -> ana şirket
	for ana in gruplar:
		for alt in gruplar[ana]:
			alt_ana[String(alt)] = String(ana)
	var liste: Dictionary = {}     # şirket -> [oturum]
	for o in oturumlar:
		if gizli_mi(_s(o["proje"])):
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
		var g := _s(kat["grup"])
		if g == "":
			sonuc.append(kat)
		elif not yazildi.has(g):
			yazildi[g] = true
			for k2 in sirali_katlar:
				if _s(k2["name"]) == g and _s(k2["grup"]) == g:
					sonuc.append(k2)
			for k2 in sirali_katlar:
				if _s(k2["grup"]) == g and _s(k2["name"]) != g:
					sonuc.append(k2)
	return sonuc


## Şirket çözümü (tek yer; Puantaj da kullanır). g: {id, baslik, son_istek, guncel_is, ilk_istek, proje}.
## Sıra: elle eşleme (oturum kimliği öneki) -> başlık -> son istek + güncel iş -> ilk istek -> cwd yol parçalarından kat adı.
func sirket_coz(g: Dictionary) -> String:
	var ad := sirket_icerik(g)
	if ad == "":
		ad = _kat_adi(_s(g.get("proje", "")))
	return ad


## Yalnız İÇERİK sinyalleri (elle eşleme, başlık, son istek + güncel iş, ilk istek); cwd'ye bakmaz, eşleşme yoksa "".
func sirket_icerik(g: Dictionary) -> String:
	_sirket_kilit.lock()
	var ad := _sirket_icerik_kilitli(g)
	_sirket_kilit.unlock()
	return ad


func _sirket_icerik_kilitli(g: Dictionary) -> String:
	var id := _s(g.get("id", ""))
	if id != "":
		for onek in oturum_sirket:
			if id.begins_with(String(onek)):
				return String(oturum_sirket[onek])
	# v9b: oturum başına KİLİT: ilk içerik eşleşmesi sonrası guncel_is/son istek yüzünden kat değişmez.
	# Yeniden çözülür: başlık değişirse ya da eşleme ayarı (imza) değişirse.
	var baslik := _s(g.get("baslik", ""))
	var imza := _esleme_imzasi_kilitli()
	if id != "" and _kilit.has(id):
		var k: Dictionary = _kilit[id]
		if k["baslik"] == baslik and k["imza"] == imza:
			return _s(k["ad"])
	var ad := sirket_bul(baslik, _s(g.get("son_istek", "")) + " " + _s(g.get("guncel_is", "")))
	if ad == "" and _s(g.get("ilk_istek", "")) != "":
		ad = sirket_bul("", _s(g["ilk_istek"]))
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


## cwd/proje yolundan kat adı: yolun parçaları sondan başa ad_haritasi'nda aranır (alt klasör: .../acme-app/frontend -> AcmeApp).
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
	saglik_ekle(_saglik_top, ozet.get("saglik", {}))   # v10.4 D2: önbellekli dosyanın sayaçları da toplanır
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
	var baslik := _s(ozet.get("baslik", ""))
	if baslik == "":
		baslik = _baslik_dosyasi(fyol.get_basename() + "/custom-title.json")
	if baslik == "":
		baslik = _kisalt(_s(ozet.get("son_istek", "")), 48)
	if baslik == "":
		baslik = _kisalt(Yazi.duz(_s(ozet.get("son_insan", ""))), 48)   # v9.6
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
	var soru_metni := Yazi.duz(_s(ozet.get("soru_metni", "")))
	var metin_soru := _s(ozet.get("son_tur_metin_soru", ""))
	if soru_metni == "" and metin_soru != "":
		soru_metni = metin_soru
	var recap_taze: bool = ozet.get("recap_taze", false)
	var recap := Yazi.duz(_s(ozet.get("recap", ""))) if recap_taze else ""
	simdiki = Yazi.duz(simdiki)
	var surum_kaynak: Array = [_s(ozet.get("son_istek", "")), soru_metni, recap]
	for p0 in plan:
		surum_kaynak.append(_s(p0.get("content", "")))
	var surum := surum_bul(surum_kaynak, baslik)
	var son_tamam := ""
	for p1 in plan:
		if p1["status"] == "completed":
			son_tamam = Yazi.duz(_s(p1["content"]))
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
		"recap": recap, "last_text": Yazi.duz(_s(ozet.get("son_metin", ""))),
		"soru": soru_metni, "secenekler": ozet.get("secenekler", []), "ask_bekliyor": bool(ozet.get("ask_bekliyor", false)), "guncel_is": guncel, "surum": surum, "last_tool": ozet.get("son_arac", ""),
		"tur_bitti": bool(ozet.get("tur_bitti", false)), "son_tur_kaynak": _s(ozet.get("son_tur_kaynak", "insan")),
		"son_tur_wrapup": bool(ozet.get("son_tur_wrapup", false)), "son_tur_soru": Yazi.duz(_s(ozet.get("son_tur_soru", ""))),
		"wrapup_kullanir": bool(ozet.get("wrapup_hic", false)), "son_tur_metin_soru": metin_soru,
		"bekleyen_arac": (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) or arka_bekliyor,
		"bekleyen_arac_ad": _s(ozet.get("bekleyen_arac_ad", "")) if (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) else ("ArkaPlan" if arka_bekliyor else ""),
		"bekleyen_arac_ts": float(ozet.get("bekleyen_arac_ts", 0.0)) if (bool(ozet.get("bekleyen_arac", false)) and yas < BEKLEYEN_ARAC_ESKI) else float(ozet.get("bekleyen_arka_ts", 0.0)),
		"arka_plan": arka_bekliyor,
		"arka_ts": float(ozet.get("bekleyen_arka_ts", 0.0)) if arka_bekliyor else 0.0,   # v10.6: sürüyor-N-dk göstergesi için arka plan komutunun başlangıcı
		"bekleme_bas": son_aktif if durum == "waiting" else 0.0,   # v10a: bekleme yaşı = şimdi - bekleme_bas
		"baglam": baglam_hesapla(int(ozet.get("baglam_token", 0)), baglam_ayar),
		"arac_say": int(ozet.get("arac_say", 0)), "arac_ts": ozet.get("arac_ts", []),
		"son_mesaj": Yazi.kisalt_sozcuk(Yazi.duz_satirli(_s(ozet.get("son_tur_metin", ""))), SON_MESAJ_MAX - 1), "local_id": local_id_of(id),
		"model": _s(ozet.get("model", "")),   # v10.1: opus | sonnet | haiku | fable | ""
		"active_skill": String(ozet.get("active_skill", "")), "skills": (ozet.get("skills", []) as Array).duplicate(),
		"workers": isciler, "_cwd": ozet.get("cwd", ""), "_son_istek": Yazi.duz(_s(ozet.get("son_istek", ""))),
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
		if _s(p.get("status", "")) == "completed":
			s = _s(p.get("content", ""))
	return s


## Satır listesinden oturum özeti çıkarır (saf fonksiyon; testler doğrudan çağırır).
static func _oturum_ozeti(satirlar: PackedStringArray) -> Dictionary:
	var o := {
		"mesaj_var": false, "tur_bitti": false, "son_ts": 0.0, "baslik": "", "son_istek": "",
		"plan": [], "recap": "", "son_metin": "", "cwd": "", "soru": false, "soru_metni": "", "secenekler": [], "ask_id": "", "ask_bekliyor": false, "recap_taze": false, "son_arac": "",
		"son_tur_kaynak": "insan", "son_tur_wrapup": false, "son_tur_soru": "", "wrapup_hic": false, "son_tur_metin": "", "son_tur_metin_soru": "", "bekleyen_arac": false, "bekleyen_arac_ad": "", "bekleyen_arac_ts": 0.0,
		"arac_say": 0, "arac_ts": [], "baglam_token": 0, "baglam_req": "", "baglam_ts": 0.0, "son_insan": "", "model": "",
		"active_skill": "", "skills": [],
	}
	var son_bitis := -1.0
	var son_baslangic := -1.0
	var plan: Array = []
	var acik := {}   # tool_use kimliği -> {ad, ts}: sonucu henüz gelmemiş araçlar (uzun komut çalışıyor olabilir)
	for satir in satirlar:
		if satir.begins_with("{\"type\":\"custom-title\""):
			var d = _json(satir)
			if d is Dictionary:
				o["baslik"] = _s(d.get("customTitle", ""))
			continue
		if satir.begins_with("{\"type\":\"agent-name\""):
			var d2 = _json(satir)
			if d2 is Dictionary and o["baslik"] == "":
				o["baslik"] = _s(d2.get("agentName", ""))
			continue
		if satir.begins_with("{\"type\":\"last-prompt\""):
			var d3 = _json(satir)
			if d3 is Dictionary and d3.has("lastPrompt"):
				o["son_istek"] = _s(d3["lastPrompt"])
			continue
		if not satir.begins_with("{\"parentUuid\""):
			continue
		if _sonuc_satiri_hizli(satir, o, acik):   # v10.4 (hata 8): araç sonucu satırı ayrıştırılmadan
			continue
		var r = _json(satir)
		if not (r is Dictionary):
			continue
		if r.get("isSidechain", false):
			continue
		# task-notification (arka plan işçisi bitti): "attachment/queued_command" kaydı olarak gelir. İnsan isteği DEĞİL: ara tur başlatır.
		var att = r.get("attachment")
		if att is Dictionary:
			if _s(att.get("type", "")) == "queued_command" and _gorev_mi(att.get("origin", r.get("origin")), str(att.get("prompt", ""))):
				var ts_a := iso_sn(_s(r.get("timestamp", "")))
				if ts_a <= 0.0:
					ts_a = maxf(float(o["son_ts"]), son_bitis) + 0.001
				son_baslangic = maxf(son_baslangic, ts_a)
				o["son_tur_kaynak"] = "gorev"
				o["son_tur_wrapup"] = false
				o["son_tur_soru"] = ""
				o["son_tur_metin"] = ""
			continue
		var tip := _s(r.get("type", ""))
		if tip != "user" and tip != "assistant":
			continue
		o["mesaj_var"] = true
		var ts := iso_sn(_s(r.get("timestamp", "")))
		o["son_ts"] = maxf(o["son_ts"], ts)
		if r.has("cwd"):
			o["cwd"] = _s(r["cwd"])
		var msg = r.get("message", {})
		if not (msg is Dictionary):
			continue
		var icerik = msg.get("content", "")
		if tip == "user":
			if icerik is Array and icerik.size() > 0 and icerik[0] is Dictionary \
					and icerik[0].get("type", "") == "tool_result":
				for kp in icerik:   # sonucu gelen araç artık beklemiyor
					if kp is Dictionary and kp.get("type", "") == "tool_result":
						acik.erase(_s(kp.get("tool_use_id", "")))
						if _s(o.get("ask_id", "")) != "" and _s(kp.get("tool_use_id", "")) == _s(o["ask_id"]):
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
				metin_u = _s(icerik[0].get("text", ""))
			son_baslangic = ts
			o["son_tur_wrapup"] = false
			o["son_tur_soru"] = ""
			o["son_tur_metin"] = ""
			if _gorev_mi(r.get("origin", msg.get("origin", r.get("turnOrigin"))), metin_u):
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
			var mk := model_kisa(_s(msg.get("model", "")))   # v10.1: son asistan mesajının modeli ("<synthetic>" boş döner)
			if mk != "":
				o["model"] = mk
			if icerik is Array:
				for parca in icerik:
					if not (parca is Dictionary):
						continue
					var pt := _s(parca.get("type", ""))
					if pt == "text":
						var t := _s(parca.get("text", "")).strip_edges()
						if t != "":
							o["son_metin"] = _kisalt(t, 240)
							o["son_tur_metin"] = t
					elif pt == "tool_use":
						var an := _s(parca.get("name", ""))
						var inp = parca.get("input", {})
						if an == "Skill" and inp is Dictionary:
							OturumAdaptor.skill_ekle(o, String(inp.get("skill", "")))
						elif OturumAdaptor.arac_norm(an) == "Read" and inp is Dictionary:
							var sk := OturumAdaptor.skill_yoldan(String(inp.get("file_path", inp.get("path", ""))))
							if sk != "":
								OturumAdaptor.skill_ekle(o, sk)
						var kimlik_t := _s(parca.get("id", ""))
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
				var rq := _s(r.get("requestId", ""))
				var bt := int(us.get("input_tokens", 0)) + int(us.get("cache_creation_input_tokens", 0)) + int(us.get("cache_read_input_tokens", 0))
				if bt > 0 and (rq == "" or rq != _s(o["baglam_req"]) or bt != int(o["baglam_token"])):
					o["baglam_token"] = bt
					o["baglam_req"] = rq
					o["baglam_ts"] = ts
			if _s(msg.get("stop_reason", "")) == "end_turn":
				son_bitis = ts
	o["plan"] = plan
	o["saglik"] = saglik_say(satirlar)   # v10.4 D2
	if _s(o["son_metin"]).ends_with("?"):
		o["soru"] = true
	o["tur_bitti"] = son_bitis >= 0.0 and son_bitis >= son_baslangic
	# wrap_up HİÇ kullanmayan oturum: tur "?" ile biten asistan metniyle kapandıysa o soru "bekliyor" sayılır (v7.1)
	# v9.6: wrap_up kullanan oturumda da İNSAN isteğine wrap_up'sız (düz metin) cevapla kapanan turda soru metni aranır (bildirim açığı)
	# v10.5.1: olay tetikli (görev/peer/alt oturum) wrap_up'sız tur da soru metni taşır (Olaylar: 3 dk sessizlikten sonra bekliyor/bitti)
	if o["tur_bitti"] and (not o["wrapup_hic"] or not o["son_tur_wrapup"]):
		o["son_tur_metin_soru"] = metin_sorusu(_s(o["son_tur_metin"]))
	o["ask_bekliyor"] = _s(o.get("ask_id", "")) != "" and acik.has(_s(o["ask_id"]))
	if o["ask_bekliyor"]:
		acik.erase(_s(o["ask_id"]))   # soru bekleyen araç (uzun komut) sayılmaz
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
		var et := _s(a.get("label", "")).strip_edges()
		var ey := _s(a.get("action", ""))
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
	var metin := _s(q0.get("question", ""))
	if qs.size() > 1:
		metin += " (+%d soru)" % (qs.size() - 1)
	o["soru_metni"] = metin
	o["soru"] = true
	var sec: Array = []
	for op in q0.get("options", []):
		if op is Dictionary and _s(op.get("label", "")) != "":
			sec.append(Yazi.duz(_s(op["label"])))
	o["secenekler"] = sec


## Masaüstü uygulamasının görev listesi araçlarını (update_plan / wrap_up) taklit eder.
static func _plan_uygula(plan: Array, ad: String, girdi, o: Dictionary) -> Array:
	if not (girdi is Dictionary):
		return plan
	if ad.ends_with("__wrap_up"):
		o["recap"] = _s(girdi.get("recap", ""))
		o["recap_taze"] = true
		o["soru_metni"] = _s(girdi.get("ask", ""))
		o["secenekler"] = secenek_etiketleri(girdi.get("actions", [])) if _s(girdi.get("ask", "")) != "" else []
		o["son_tur_wrapup"] = true
		o["wrapup_hic"] = true
		o["son_tur_soru"] = _s(girdi.get("ask", "")) if _s(girdi.get("ask", "")) != "" else ("Karar bekliyor" if girdi.get("blocked", false) else "")
		if _s(girdi.get("ask", "")) != "" or girdi.get("blocked", false):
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
				yeni.append({"content": _s(it.get("content", "")), "status": _s(it.get("status", "pending"))})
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
		var meta = _json(FileAccess.get_file_as_string(sdir + "/" + f))
		if not (meta is Dictionary):
			continue
		var bitti: bool = meta.get("finished", false) == true
		var ob = _onbellek.get(jyol)
		var ozet: Dictionary
		var boyut := _boyut(jyol)
		if ob != null and ob["mtime"] == mt and ob["size"] == boyut:
			ozet = ob["veri"]
		else:
			ozet = _isci_ozeti(jyol, ob["veri"] if ob != null else {}, false)   # v10.4: tur_say yalnız gösterilen işçilerde (aşağıda)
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
			"type": _s(meta.get("agentType", "general-purpose")),
			"desc": _s(meta.get("description", "")),
			"model": model_kisa(_s(meta.get("model", ""))),
			"state": durum,
			"started": ozet.get("baslangic", mt),
			"last_active": son,
			"tool_count": ozet.get("arac_sayisi", 0),
			"last_tool": ozet.get("son_arac", ""),
			"active_skill": String(ozet.get("active_skill", "")),
			"skills": (ozet.get("skills", []) as Array).duplicate(),
			"bekleyen": "arka" if arka_bekliyor else ("arac" if arac_bekliyor else ""),
			"tur_say": 1,   # v10.3: ilk istem + yöneticiden gelen ek talimatlar (v10.4: aşağıda yalnız gösterilenler için sayılır)
			"_jyol": jyol,
		})
	sonuc.sort_custom(func(a, b):
		var ca := 0 if a["state"] == "working" else 1
		var cb := 0 if b["state"] == "working" else 1
		if ca != cb:
			return ca < cb
		return a["last_active"] > b["last_active"])
	sonuc = sonuc.slice(0, MAX_ISCI)
	# v10.4 (hata 8): tur_say bütün dosyayı tarar (yüzlerce MB); yalnız gösterilen ≤MAX_ISCI işçide, önbellekteki özete artımlı işlenir
	for w in sonuc:
		var jy := _s(w["_jyol"])
		w.erase("_jyol")
		var vo: Dictionary = _onbellek[jy]["veri"]
		_tur_say_isle(jy, vo, vo)
		w["tur_say"] = 1 + int(vo.get("tur_ek", 0))
	return sonuc


func _isci_ozeti(jyol: String, eski: Dictionary = {}, tur := true) -> Dictionary:
	var o := {"baslangic": 0.0, "arac_sayisi": 0, "son_arac": "", "son_ts": 0.0, "bekleyen_arac": false, "bekleyen_arka": false, "tur_ek": 0, "tur_ofset": 0, "active_skill": "", "skills": []}
	if tur:
		_tur_say_isle(jyol, eski, o)
	else:   # v10.4: tur sayımı çağırana kalır (_isciler_oku yalnız gösterilenlerde); artımlı durum taşınır
		o["tur_ofset"] = int(eski.get("tur_ofset", 0))
		o["tur_ek"] = int(eski.get("tur_ek", 0))
	var f := FileAccess.open(jyol, FileAccess.READ)
	if f == null:
		return o
	var ilk := f.get_line()
	f.close()
	var d = _json(ilk)
	if d is Dictionary:
		o["baslangic"] = iso_sn(_s(d.get("timestamp", "")))
	var satirlar := _kuyruk_satirlari(jyol, KUYRUK_BAYT)
	for i in range(satirlar.size() - 1, -1, -1):   # son GERÇEK mesaj satırının zaman damgası
		if satirlar[i].begins_with("{\"parentUuid\""):
			var rs = _json(satirlar[i])
			if rs is Dictionary and _s(rs.get("type", "")) in ["user", "assistant"]:
				o["son_ts"] = iso_sn(_s(rs.get("timestamp", "")))
				break
	var cozulen := {}   # v10.4: satır sırası -> ayrıştırılmış sözlük (aynı satır iki kez JSON'a çevrilmez)
	_isci_bekleyen(satirlar, o, cozulen)
	for i in satirlar.size():
		var satir: String = satirlar[i]
		if satir.find("\"tool_use\"") < 0 or not satir.begins_with("{\"parentUuid\""):
			continue
		var r = cozulen[i] if cozulen.has(i) else _json(satir)
		if not (r is Dictionary) or _s(r.get("type", "")) != "assistant":
			continue
		var mr = r.get("message", {})
		var icerik = mr.get("content", []) if mr is Dictionary else []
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
					o["son_arac"] = _s(p.get("name", ""))
	return o


## v10.3 E4: işçiye DIŞARIDAN gelen ek talimat sayısı (ilk istem hariç; tur_say = 1 + tur_ek). Artımlı: eski özetin tur_ofset'inden okur.
## Sayılan: origin.kind == "coordinator" olan user satırı (SendMessage / çalışırken gelen mesaj) ya da attachment.queued_command.
## Sayılmayan: tool_result, task-notification, peer (alt işçinin hand-back raporu), isMeta sistem satırları, ilk istem.
const KOORD := "\"origin\":{\"kind\":\"coordinator\""

func _tur_say_isle(jyol: String, eski: Dictionary, o: Dictionary) -> void:
	var ofs := int(eski.get("tur_ofset", 0))
	var ek := int(eski.get("tur_ek", 0))
	var f := FileAccess.open(jyol, FileAccess.READ)
	if f == null:
		return
	var boyut := f.get_length()
	if boyut < ofs:
		ofs = 0
		ek = 0
	f.seek(ofs)
	var kalan := PackedByteArray()
	var pos := ofs
	while pos < boyut:
		var buf := f.get_buffer(mini(16 * 1024 * 1024, boyut - pos))
		if buf.size() == 0:
			break
		pos += buf.size()
		if kalan.size() > 0:
			buf = kalan + buf
		var s := 0
		while true:
			var e := buf.find(10, s)
			if e < 0:
				break
			if e - s > 24 and buf[s] == 123 and buf[s + 2] == 112:   # {"p...
				var bas := buf.slice(s, mini(e, s + 700)).get_string_from_ascii()
				var aday := bas.find("\"type\":\"queued_command\"") >= 0 \
						or (bas.find("\"type\":\"user\"") >= 0 and bas.find("\"tool_result\"") < 0)
				if aday and buf.slice(s, e).get_string_from_ascii().find(KOORD) >= 0:
					ek += 1
			s = e + 1
		kalan = buf.slice(s)
	f.close()
	o["tur_ofset"] = pos - kalan.size()
	o["tur_ek"] = ek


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
			var rw = _json(satir)
			if rw is Dictionary and _s(rw.get("type", "")) == "assistant":
				son_wrap = maxf(son_wrap, iso_sn(_s(rw.get("timestamp", ""))))
		if not satir.begins_with("{\"parentUuid\"") or satir.find("\"tool_result\"") < 0:
			continue
		if satir.find("in background") < 0 and satir.find("to the background") < 0:
			continue
		var r = _json(satir)
		if not (r is Dictionary) or r.get("isSidechain", false):
			continue
		var msg = r.get("message", {})
		var icerik = msg.get("content", []) if msg is Dictionary else []
		if not (icerik is Array):
			continue
		for p in icerik:
			if p is Dictionary and _s(p.get("type", "")) == "tool_result":
				# Yalnız aracın KENDİ bildirimi: metin bu kalıpla BAŞLAMALI (grep/cat çıktısında alıntılanan başka transcript satırları sayılmaz)
				var c = p.get("content", "")
				var metin := ""
				if c is String:
					metin = c
				elif c is Array and c.size() > 0 and c[0] is Dictionary:
					metin = _s(c[0].get("text", ""))
				metin = metin.strip_edges()
				if metin.begins_with("Command running in background") or metin.begins_with("Command was moved to the background"):
					var m2 := idrx.search(metin.substr(0, 120))
					if m2 != null:
						arka[m2.get_string(1)] = iso_sn(_s(r.get("timestamp", "")))
	if son_wrap > 0.0:
		for k in arka.keys():
			if float(arka[k]) < son_wrap:
				arka.erase(k)
	return arka


## v9c: işçi kuyruğunda (a) sonucu gelmemiş tool_use ("bekleyen_arac") ve (b) başlatılıp bildirimi gelmemiş arka plan görevi ("bekleyen_arka") var mı.
## (b): tool_result "...running in background with ID: X" / "...moved to the background (ID: X)"; kapanış = <task-notification><task-id>X</task-id>.
## Gerçek vaka: işçi arka plan koşusu başlatıp end_turn yazar, 1-3 saat satır yazmaz; Claude "1 subagent working" der.
static func _isci_bekleyen(satirlar: PackedStringArray, o: Dictionary, cozulen = null) -> void:
	var acik := {}
	var arka := {}
	var idrx := RegEx.new()
	idrx.compile("(?:with ID: |\\(ID: )([A-Za-z0-9]+)")
	var tidrx := RegEx.new()
	tidrx.compile("<task-id>([A-Za-z0-9]+)</task-id>")
	for i in satirlar.size():
		var satir: String = satirlar[i]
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
		# v10.4 (hata 8): yalnız tool_result taşıyan düz satır (arka plan metni yok) ayrıştırılmaz; kimlikler dize aramasıyla
		if sonuc and not tid and not tur and satir.find("in background") < 0 and satir.find("to the background") < 0:
			var ids = _sonuc_kimlikleri(satir)
			if ids != null:
				for k in ids:
					acik.erase(k)
				continue
		var r = _json(satir)
		if cozulen is Dictionary:
			cozulen[i] = r
		if not (r is Dictionary):
			continue
		var msg = r.get("message", {})
		var icerik = msg.get("content", []) if msg is Dictionary else []
		if not (icerik is Array):
			continue
		for p in icerik:
			if not (p is Dictionary):
				continue
			var pt := _s(p.get("type", ""))
			if pt == "tool_use":
				acik[_s(p.get("id", ""))] = true
			elif pt == "tool_result":
				acik.erase(_s(p.get("tool_use_id", "")))
				var metin := JSON.stringify(p.get("content", ""))
				if metin.find("in background") >= 0 or metin.find("to the background") >= 0:
					var m2 := idrx.search(metin)
					if m2 != null:
						arka[m2.get_string(1)] = true
	acik.erase("")
	o["bekleyen_arac"] = not acik.is_empty()
	o["bekleyen_arka"] = not arka.is_empty()


# ---------------------------------------------------------------- yardımcılar

## v10.4 D2: kuyruk satırlarının sağlık sayaçları (JSON ayrıştırma YOK; dize araması).
## satir: incelenen satır. bozuk: '{' ile başlamayan, '}' ile bitmeyen ya da `"type":"` taşımayan satır. Son satır yazılmakta olabilir:
## bozuksa sayılmaz (canlı yazım). tür: `{"type":"X"` ile başlayan satırda X; parentUuid'li satırda üst düzey tür
## (`"type":"X","uuid"|"message"|"subtype"` — iç içe parçalar bu anahtarlarla gelmez). surum: görülen en büyük `"version"`.
## asistan / kullanici: kanarya için beklenen biçimde (assistant + message + usage + timestamp) ve user satırı görüldü mü.
static var _tur_rx: RegEx = null

static func saglik_say(satirlar: PackedStringArray) -> Dictionary:
	if _tur_rx == null:
		var rx := RegEx.new()
		rx.compile("\"type\":\"([^\"]{1,64})\",\"(?:uuid|message|subtype)\"")
		_tur_rx = rx
	var sg := {"satir": 0, "bozuk": 0, "bilinmeyen": 0, "turler": {}, "surum": "", "asistan": false, "kullanici": false}
	var n := satirlar.size()
	for i in n:
		var s: String = satirlar[i]
		var son := i == n - 1
		var tur := ""
		var saglam := s.begins_with("{") and s.ends_with("}")
		if saglam:
			if s.begins_with("{\"type\":\""):
				var j := s.find("\"", 9)
				tur = s.substr(9, j - 9) if j > 9 else ""
			else:
				var m := _tur_rx.search(s) if s.begins_with("{\"parentUuid\"") else null
				if m != null:
					tur = m.get_string(1)
				else:
					var k := s.find("\"type\":\"")
					if k >= 0:
						var j2 := s.find("\"", k + 8)
						tur = s.substr(k + 8, j2 - k - 8) if j2 > k + 8 else ""
		if not saglam or tur == "":
			if not son:
				sg["satir"] += 1
				sg["bozuk"] += 1
			continue
		sg["satir"] += 1
		if not (tur in BILINEN_TUR):
			sg["bilinmeyen"] += 1
			sg["turler"][tur] = int(sg["turler"].get(tur, 0)) + 1
		elif tur == "assistant":
			if not sg["asistan"] and s.find("\"message\"") >= 0 and s.find("\"usage\"") >= 0 and s.find("\"timestamp\"") >= 0:
				sg["asistan"] = true
		elif tur == "user":
			sg["kullanici"] = true
		var v := s.rfind("\"version\":\"")
		if v >= 0:
			var e := s.find("\"", v + 11)
			var ver := s.substr(v + 11, e - v - 11) if e > v + 11 else ""
			if ver.length() <= 32 and surum_buyuk(ver, String(sg["surum"])):
				sg["surum"] = ver
	return sg


## a > b mi (noktalı sayısal sürüm; sayı olmayan parça 0). Boş a hiçbir zaman büyük değil.
static func surum_buyuk(a: String, b: String) -> bool:
	if a == "" or not a.substr(0, 1).is_valid_int():
		return false
	if b == "":
		return true
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := pa[i].to_int() if i < pa.size() else 0
		var y := pb[i].to_int() if i < pb.size() else 0
		if x != y:
			return x > y
	return false


## Dosya sayaçlarını toplama ekler (top: tara() turu boyunca).
static func saglik_ekle(top: Dictionary, sg: Dictionary) -> void:
	if sg.is_empty():
		return
	for k in ["satir", "bozuk", "bilinmeyen"]:
		top[k] = int(top.get(k, 0)) + int(sg.get(k, 0))
	var tt: Dictionary = top.get("turler", {})
	for t in sg.get("turler", {}):
		tt[t] = int(tt.get(t, 0)) + int(sg["turler"][t])
	top["turler"] = tt
	if surum_buyuk(String(sg.get("surum", "")), String(top.get("surum", ""))):
		top["surum"] = sg["surum"]
	top["asistan"] = bool(top.get("asistan", false)) or bool(sg.get("asistan", false))
	top["kullanici"] = bool(top.get("kullanici", false)) or bool(sg.get("kullanici", false))


## Toplamdan tara()["saglik"] sözlüğü: {satir, bozuk, bilinmeyen, bilinmeyen_turler (en sık 5), cc_surum, kanarya, uyari, sebep}.
## kanarya true = sağlam (yeterli satırda beklenen assistant + user satırı görüldü). sebep önceliği: kanarya > bozuk > bilinmeyen.
static func saglik_sonuc(top: Dictionary) -> Dictionary:
	var satir := int(top.get("satir", 0))
	var bozuk := int(top.get("bozuk", 0))
	var bil := int(top.get("bilinmeyen", 0))
	var tt: Dictionary = top.get("turler", {})
	var sirali := tt.keys()
	sirali.sort_custom(func(a, b): return int(tt[a]) > int(tt[b]) or (int(tt[a]) == int(tt[b]) and String(a) < String(b)))
	var ilk5 := {}
	for t in sirali.slice(0, 5):
		ilk5[t] = int(tt[t])
	var kanarya := satir < SAGLIK_KANARYA_MIN or (bool(top.get("asistan", false)) and bool(top.get("kullanici", false)))
	var sebep := ""
	if not kanarya:
		sebep = "kanarya"
	elif satir >= SAGLIK_MIN and float(bozuk) / float(satir) > SAGLIK_BOZUK_ORAN:
		sebep = "bozuk"
	elif satir >= SAGLIK_MIN and float(bil) / float(satir) > SAGLIK_BILINMEYEN_ORAN:
		sebep = "bilinmeyen"
	return {"satir": satir, "bozuk": bozuk, "bilinmeyen": bil, "bilinmeyen_turler": ilk5, "cc_surum": String(top.get("surum", "")),
		"kanarya": kanarya, "uyari": sebep != "", "sebep": sebep}


## v10.4: null-güvenli dize (JSON'da `"alan": null` -> ""; String(null) SCRIPT ERROR verir).
static func _s(v) -> String:
	if v is String:
		return v
	if v == null:
		return ""
	return str(v)


## v10.4: sessiz JSON ayrıştırma (bozuk satırda "Parse JSON failed" basmaz; hata -> null).
## Araç çıktısındaki `\u0000` kaçışları (UTF-16 metin) Godot'ta her biri için "Unexpected NUL character" uyarısı basar ve U+FFFD olur;
## aynı sonuç uyarısız: ayrıştırmadan önce `�` yapılır (çift ters bölüyle kaçışlı "\\u0000" metnine dokunulmaz).
static func _json(s: String):
	if s.find("\\u0000") >= 0:
		s = _nul_temizle(s)
	var j := JSON.new()
	if j.parse(s) != OK:
		return null
	return j.data


static func _nul_temizle(s: String) -> String:
	var parca := PackedStringArray()
	var bas := 0
	var i := s.find("\\u0000")
	while i >= 0:
		var k := i - 1
		while k >= 0 and s.unicode_at(k) == 92:
			k -= 1
		if (i - 1 - k) % 2 == 0:   # önündeki ters bölü sayısı çift: gerçek kaçış
			parca.append(s.substr(bas, i - bas))
			parca.append("\\ufffd")
			bas = i + 6
		i = s.find("\\u0000", i + 6)
	parca.append(s.substr(bas))
	return "".join(parca)


## v10.4 (hata 8): yalnız tool_result taşıyan satırdaki `{"tool_use_id":"X","type":"tool_result"` kimlikleri (JSON ayrıştırmadan).
## Biçim beklenenden farklıysa (yarım satır, başka alan sırası, sayı tutmuyor) null -> çağıran tam ayrıştırmaya döner.
## Arama message bölgesinde yapılır (`"toolUseResult":` sonrası hariç); dize içindeki tırnaklar kaçışlı olduğundan eşleşme yalnız yapısaldır.
static func _sonuc_kimlikleri(satir: String):
	if not satir.ends_with("}"):
		return null
	var son := satir.find("\"toolUseResult\":")
	var bolge := satir if son < 0 else satir.substr(0, son)
	var tip := bolge.count("\"type\":\"tool_result\"")
	if tip == 0:
		return null
	var ids: Array = []
	var anahtar := "{\"tool_use_id\":\""
	var i := bolge.find(anahtar)
	while i >= 0:
		var a := i + anahtar.length()
		var b := bolge.find("\"", a)
		if b < 0 or bolge.substr(b, 22) != "\",\"type\":\"tool_result\"":
			return null
		ids.append(bolge.substr(a, b - a))
		i = bolge.find(anahtar, b)
	return ids if ids.size() == tip else null


## v10.4 (hata 8): müdür kuyruğundaki "yalnız araç sonucu" user satırını JSON ayrıştırmadan işler (bu satırlar dosya içeriği taşır, kuyruğun çoğu).
## Etkisi _oturum_ozeti'nin tool_result dalıyla aynı: mesaj_var, son_ts, cwd, açık araç / seçenekli soru kapanışı. Emin olamazsa false (tam yol).
static func _sonuc_satiri_hizli(satir: String, o: Dictionary, acik: Dictionary) -> bool:
	var bas := satir.substr(0, 700)
	if bas.find("\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":[{\"tool_use_id\":\"") < 0:
		return false
	if satir.find("\"attachment\":") >= 0:
		return false
	var ids = _sonuc_kimlikleri(satir)
	if ids == null:
		return false
	if bas.find("\"isSidechain\":true") >= 0:
		return true
	var ts := _ust_ts(satir)
	if ts < 0.0:
		return false
	var cwd = null
	var ci := satir.rfind(",\"cwd\":\"")
	if ci >= 0:
		var a := ci + 8
		var b := a
		var n := satir.length()
		while b < n:
			var c := satir.unicode_at(b)
			if c == 92:
				b += 2
				continue
			if c == 34:
				break
			b += 1
		if b >= n or satir.substr(b, 15) != "\",\"sessionId\":\"":
			return false
		cwd = _json("\"" + satir.substr(a, b - a) + "\"")
		if not (cwd is String):
			return false
	o["mesaj_var"] = true
	o["son_ts"] = maxf(o["son_ts"], ts)
	if cwd != null:
		o["cwd"] = cwd
	for k in ids:
		acik.erase(k)
		if _s(o.get("ask_id", "")) != "" and k == _s(o["ask_id"]):
			o["ask_id"] = ""
			o["soru"] = false
			o["soru_metni"] = ""
			o["secenekler"] = []
	return true


## v10.4: üst düzey zaman damgası (`"uuid":"<36>","timestamp":"…"`), JSON ayrıştırmadan; bulunamazsa -1.
static func _ust_ts(satir: String) -> float:
	var i := satir.find("\",\"timestamp\":\"")
	while i >= 44:
		if satir.substr(i - 44, 8) == "\"uuid\":\"":
			var a := i + 15
			var b := satir.find("\"", a)
			return iso_sn(satir.substr(a, b - a)) if b > a else -1.0
		i = satir.find("\",\"timestamp\":\"", i + 1)
	return -1.0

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
## v10.5.1: "?" yoksa SON cümlede dar bir örtük soru kalıbı aranır (ORTUK_SORU; "istersen … söyle", "onaylarsan", "let me know" …).
static func metin_sorusu(t: String) -> String:
	t = t.strip_edges()
	while t.ends_with("*") or t.ends_with("`") or t.ends_with("_"):
		t = t.substr(0, t.length() - 1).strip_edges()
	if not t.ends_with("?"):
		return ortuk_soru(t)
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


## v10.5.1: "?" ile bitmeyen metnin son cümlesi kullanıcıdan karar/cevap istiyorsa o cümle, yoksa "".
## Dar liste: yalnız ikinci tekil şahsa yönelen koşul/istek kalıpları; "istersen" tek başına değil, aynı cümlede bir istek fiiliyle.
const ORTUK_SORU := ["ister misin", "ister misiniz", "onaylarsan", "onaylarsanız", "onay verirsen", "onay verirseniz", "hangisini istersin", "hangisini seçersin",
	"let me know if", "let me know which", "let me know whether", "should i go ahead", "want me to", "would you like me to", "if you'd like, i can", "if you want, i can", "your call"]
const ORTUK_ISTERSEN := ["istersen", "istersek", "isterseniz", "dilersen", "dilerseniz", "uygunsa", "uygun görürsen"]
const ORTUK_ISTEK := ["söyle", "yaz", "de", "ekleyeyim", "yapayım", "başlayayım", "geçeyim", "açayım", "göndereyim", "yayınlayayım", "düzelteyim", "haber ver", "bildir"]
static func ortuk_soru(t: String) -> String:
	var satirlar := t.strip_edges().split("
", false)
	if satirlar.is_empty():
		return ""
	var son := Yazi.duz(String(satirlar[satirlar.size() - 1])).strip_edges()
	var bas := 0
	for ayrac in [". ", "! ", "? "]:
		var i := son.rfind(ayrac, son.length() - 2)
		if i >= 0:
			bas = maxi(bas, i + 2)
	var cumle := son.substr(bas).strip_edges()
	var k := " " + cumle.replace("İ", "i").to_lower() + " "
	for kalip in ORTUK_SORU:
		if k.find(String(kalip)) >= 0:
			return _kisalt(cumle, 160)
	var kk := k   # istek fiili tam sözcük olmalı ("yazdım" sayılmaz)
	for nokta in [".", ",", ";", ":", "!", "(", ")", "\"", "'"]:
		kk = kk.replace(nokta, " ")
	for a in ORTUK_ISTERSEN:
		if k.find(" " + String(a)) >= 0:
			for f in ORTUK_ISTEK:
				if kk.find(" " + String(f) + " ") >= 0:
					return _kisalt(cumle, 160)
	return ""


static func _kisalt(s: String, n: int) -> String:
	s = s.replace("\n", " ").strip_edges()
	return s if s.length() <= n else s.substr(0, n - 1) + "…"


func _baslik_dosyasi(yol: String) -> String:
	if not FileAccess.file_exists(yol):
		return ""
	var d = _json(FileAccess.get_file_as_string(yol))
	return _s(d.get("customTitle", "")) if d is Dictionary else ""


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
## v10.5.1: origin yoksa satırın turnOrigin dizesi gelir ("host_synthetic" = "başlattığın oturum tur bitirdi" olayı, "task_notification", "peer").
static func _gorev_mi(origin, metin: String) -> bool:
	if origin is String:
		if origin == "host_synthetic" or origin == "task_notification" or origin == "peer":
			return true
		if origin == "human":
			return false
	if origin is Dictionary:
		var k := _s(origin.get("kind", ""))
		if k == "task-notification" or k == "peer":
			return true
		if k == "human":
			return false
	var m := _hatirlatma_at(metin)
	# v10.4.1: alt ajan teslimi / oturumlar arası mesaj bazen origin'siz ve başında <system-reminder> bloklarıyla gelir (gerçek veri)
	if m.begins_with("<task-notification>") or m.begins_with("Another Claude session sent a message") 		or m.begins_with("<agent-message") or m.begins_with("<cross-session-message"):
		return true
	# v10.5.1: yalnız hatırlatma bloklarından oluşan "The session … you started (local_…) finished a turn" olayı (turnOrigin'siz eski sürüm)
	return m == "" and metin.find(" you started (local_") >= 0


## v10.4.1: metnin başındaki <system-reminder>…</system-reminder> bloklarını atar (en çok 8 blok).
static func _hatirlatma_at(metin: String) -> String:
	var m := metin.strip_edges()
	for _i in 8:
		if not m.begins_with("<system-reminder"):
			break
		var son := m.find("</system-reminder>")
		if son < 0:
			break
		m = m.substr(son + "</system-reminder>".length()).strip_edges()
	return m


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
		var el := _s(kat_ad_elle.get(String(ad), ""))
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
	var b := _s(bul["ad"])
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
		var p := _s(o["proje"])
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
const LOCAL_TAM_BAYT := 4 * 1024 * 1024   # v10.2: bundan küçük local_*.json tamamen okunur (gerçek veri: en büyük 318 KB, ort. 300 KB)
const SON_MESAJ_MAX := 1500
var claude_data_kok := ""               # boşsa OFIS_CLAUDE_DATA ya da %LOCALAPPDATA%/Claude-Data
var _local_onb: Dictionary = {}         # dosya yolu -> {mt, local, cli:[...]}
var _local_harita: Dictionary = {}      # cli kimliği -> local_ kimliği
var _local_bilgi: Dictionary = {}       # v10.2: local_ kimliği -> {ust, ad_kisa, ust_baslik, baslik, model, cwd}
var _local_cli: Dictionary = {}         # v10.2: local_ kimliği -> [cli kimlikleri] (ters harita)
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
	var buf := PackedByteArray()
	var bas: String
	var tail: String
	if n <= LOCAL_TAM_BAYT:   # v10.2: spawnedFrom dosyanın ortasında olabilir -> tamamı okunur (tam JSON.parse YOK: 63 dosyada 505 ms; bul ~55 ms)
		buf = f.get_buffer(n)
		bas = buf.get_string_from_ascii()   # bayt = karakter: konumlar bayt dizisiyle aynı; UTF-8 yalnız alınan dilimde çözülür
		tail = bas
	else:
		bas = f.get_buffer(mini(n, LOCAL_BAS_BAYT)).get_string_from_ascii()
		f.seek(maxi(LOCAL_BAS_BAYT, n - LOCAL_SON_BAYT))
		tail = f.get_buffer(mini(n - f.get_position(), LOCAL_SON_BAYT)).get_string_from_ascii()
	f.close()
	var loc := _json_deger(bas, "sessionId")
	var cli: Array = []
	var c1 := _json_deger(bas, "cliSessionId")
	if c1 != "":
		cli.append(c1)
	var c2 := _json_deger(tail, "lastAssistantCliSessionId", true)
	if c2 == "":
		c2 = _json_deger(bas, "lastAssistantCliSessionId")
	if c2 != "" and not (c2 in cli):
		cli.append(c2)
	if not loc.begins_with("local_"):
		return {}
	var d := {"mt": mt, "local": loc, "cli": cli, "ust": "", "ad_kisa": "", "ust_baslik": "", "baslik": "", "model": "", "cwd": ""}
	if not buf.is_empty():
		# v10.2: üretim zinciri. spawnedFrom = {sessionId (üst local_), title (üstün başlığı), name (bu oturumun kısa adı), ...}
		var sf := _json_nesne(bas, buf, "spawnedFrom")
		var u := _s(sf.get("sessionId", ""))
		d["ust"] = u if u.begins_with("local_") and u != loc else ""
		d["ad_kisa"] = _s(sf.get("name", ""))
		d["ust_baslik"] = _s(sf.get("title", ""))
		var sf_i := bas.find("\"spawnedFrom\":{")
		var ts_i := bas.find("\",\"titleSource\"")   # üst düzey title hemen titleSource'tan önce yazılır
		var tb := bas.rfind("\"title\":\"", ts_i) if ts_i > 0 else bas.find("\"title\":\"")
		if tb >= 0 and (ts_i > 0 or sf_i < 0 or tb < sf_i):
			d["baslik"] = _json_dize(bas, buf, tb + 9)
		var mi := bas.find("\"model\":\"")
		if mi >= 0 and (sf_i < 0 or mi < sf_i):
			d["model"] = model_kisa(_json_dize(bas, buf, mi + 9))
		var ci := bas.find("\"cwd\":\"")
		if ci >= 0 and (sf_i < 0 or ci < sf_i):
			d["cwd"] = _json_dize(bas, buf, ci + 7)
	if cli.is_empty() and _s(d["ust"]) == "":
		return {}
	return d


## v10.2: i = açılış tırnağından sonraki konum; kaçışsız tırnağa kadarki dize UTF-8 çözülüp JSON kaçışlarından arındırılır.
static func _json_dize(s: String, buf: PackedByteArray, i: int) -> String:
	var j := i
	var n := s.length()
	while j < n:
		var c := s.unicode_at(j)
		if c == 92:   # ters bölü: sonraki karakter kaçışlı
			j += 2
			continue
		if c == 34:
			break
		j += 1
	if j >= n:
		return ""
	var ham := buf.slice(i, j).get_string_from_utf8()
	var v = _json("\"" + ham + "\"")
	return String(v) if v is String else ham


## v10.2: `"anahtar":{...}` nesnesi (dize içindeki parantezler sayılmaz); yalnız o dilim JSON olarak ayrıştırılır. Yoksa {}.
static func _json_nesne(s: String, buf: PackedByteArray, anahtar: String) -> Dictionary:
	var k := "\"%s\":{" % anahtar
	var i := s.find(k)
	if i < 0:
		return {}
	i += k.length() - 1
	var j := i
	var n := s.length()
	var derin := 0
	var dizede := false
	while j < n:
		var c := s.unicode_at(j)
		if dizede:
			if c == 92:
				j += 1
			elif c == 34:
				dizede = false
		elif c == 34:
			dizede = true
		elif c == 123:
			derin += 1
		elif c == 125:
			derin -= 1
			if derin == 0:
				break
		j += 1
	if j >= n:
		return {}
	var v = _json(buf.slice(i, j + 1).get_string_from_utf8())
	return v if v is Dictionary else {}


## Dizini tarar (en sık LOCAL_TARAMA_SN'de bir; zorla = test). Yeni/değişen dosyalar okunur, kalanlar önbellekten gelir.
func local_tara(zorla := false) -> void:
	var simdi := Time.get_ticks_msec()
	if not zorla and simdi - _local_son_ms < int(LOCAL_TARAMA_SN * 1000.0):
		return
	_local_son_ms = simdi
	var kokd := _claude_data_yolu()
	if kokd == "" or not DirAccess.dir_exists_absolute(kokd):
		_local_harita.clear()
		_local_bilgi.clear()
		_local_cli.clear()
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
	_local_bilgi.clear()
	_local_cli.clear()
	for yol in _local_onb:
		var d: Dictionary = _local_onb[yol]
		if d.is_empty():
			continue
		var lid := _s(d["local"])
		_local_bilgi[lid] = {"ust": d.get("ust", ""), "ad_kisa": d.get("ad_kisa", ""), "ust_baslik": d.get("ust_baslik", ""),
			"baslik": d.get("baslik", ""), "model": d.get("model", ""), "cwd": d.get("cwd", "")}
		if not _local_cli.has(lid):
			_local_cli[lid] = []
		for c in d.get("cli", []):
			_local_harita[String(c)] = lid
			_local_cli[lid].append(String(c))


## Transcript (cli) kimliği -> Claude uygulamasındaki `local_<uuid>`; bulunamazsa "".
func local_id_of(cli_id: String) -> String:
	return _s(_local_harita.get(cli_id, ""))


# ---------------------------------------------------------------- v10.2: üretim zinciri (kim kimin altında çalışıyor)
## Müdürlere tek geçişte eklenir (tara() sonunda, katlar kurulduktan sonra; kaynak `_local_bilgi` = local_*.json spawnedFrom):
##   ust, ust_mid, ust_baslik, kok, derinlik, ata (kok -> üst local_id dizisi, yalnız aynı proje), rutbe, serit, serit_kaynak,
##   cocuk_say (bu oturumdan başlatılmış local oturum sayısı, pencere dışı dahil), torun_etkin (çıktıdaki bir torun working/delegating/waiting).
## Görünümler alanları `Zincir` (scripts/zincir.gd) yardımcılarıyla kullanır.
const ZINCIR_MAX_ADIM := 64
const SERIT_MAX := 14
const SERIT_ONEKLER := ["ff", "fluff", "frenzy", "overtime"]   # dil: yok (başlık öneki ayıklama)
const ETKIN := ["working", "delegating", "waiting"]


func zincir_uygula(katlar: Array) -> void:
	var by_local := {}   # local_id -> {m, kat, yol} (aynı local'e birden çok transcript düşerse en yenisi)
	var hepsi: Array = []
	for kat in katlar:
		for m in kat["managers"]:
			hepsi.append(m)
			var l := _s(m.get("local_id", ""))
			if l != "" and (not by_local.has(l) or float(m["last_active"]) > float(by_local[l]["m"]["last_active"])):
				by_local[l] = {"m": m, "kat": _s(kat["name"]), "yol": _s(kat["path"])}
	var cocuk := {}
	for l in _local_bilgi:
		var u := _s(_local_bilgi[l].get("ust", ""))
		if u != "":
			cocuk[u] = int(cocuk.get(u, 0)) + 1
	for kat in katlar:
		for m in kat["managers"]:
			_zincir_mudur(m, _s(kat["name"]), _s(kat["path"]), by_local)
			var l2 := _s(m.get("local_id", ""))
			m["cocuk_say"] = int(cocuk.get(l2, 0)) if l2 != "" else 0
			m["torun_etkin"] = false
	for m in hepsi:   # etkin müdürün bütün ataları (proje sınırı yok) "etkin torunlu" olur
		if not (_s(m["state"]) in ETKIN):
			continue
		var u := _s(m.get("ust", ""))
		var gor := {_s(m.get("local_id", "")): true}
		var adim := 0
		while u != "" and not gor.has(u) and adim < ZINCIR_MAX_ADIM:
			gor[u] = true
			adim += 1
			if by_local.has(u):
				by_local[u]["m"]["torun_etkin"] = true
			if model_kisa(_s(_local_bilgi.get(u, {}).get("model", ""))) == "fable":
				break   # v10.2: yayılım direktörde durur; direktörün ataları devir halkasıdır, amiri değil
			u = _s(_local_bilgi.get(u, {}).get("ust", ""))


func _zincir_mudur(m: Dictionary, katad: String, katyol: String, by_local: Dictionary) -> void:
	var lid := _s(m.get("local_id", ""))
	var b: Dictionary = _local_bilgi.get(lid, {}) if lid != "" else {}
	var ust := _s(b.get("ust", ""))
	m["ust"] = ust
	m["ust_mid"] = String(by_local[ust]["m"]["id"]) if ust != "" and by_local.has(ust) else ""
	var ub := ""
	if ust != "":
		ub = _s(_local_bilgi.get(ust, {}).get("baslik", ""))
		if ub == "" and by_local.has(ust):
			ub = String(by_local[ust]["m"]["title"])
		if ub == "":
			ub = _s(b.get("ust_baslik", ""))
	m["ust_baslik"] = _kisalt(Yazi.duz(ub), 60) if ub != "" else ""
	# kok: aynı projede kalarak çıkılabilen en üst halka (başka projeye geçince, dosyası olmayan üstte ya da döngüde durur)
	var benyol := _proje_yolu(_s(b.get("cwd", "")), katyol)
	var cur := lid
	var ata: Array = []
	var gor := {lid: true}
	while lid != "" and ata.size() < ZINCIR_MAX_ADIM:
		var u := _s(_local_bilgi.get(cur, {}).get("ust", ""))
		if u == "" or gor.has(u) or not _local_bilgi.has(u):
			break
		var ukat := String(by_local[u]["kat"]) if by_local.has(u) else ""
		var uyol := _proje_yolu(_s(_local_bilgi[u].get("cwd", "")), String(by_local[u]["yol"]) if by_local.has(u) else "")
		if not _ayni_proje(katad, benyol, ukat, uyol):
			break
		gor[u] = true
		ata.push_front(u)
		cur = u
	m["kok"] = cur
	m["derinlik"] = ata.size()
	m["ata"] = ata
	# rütbe
	var model := _s(m.get("model", ""))
	if model == "":
		model = _s(b.get("model", ""))
	var rutbe := ""
	if model == "fable":
		rutbe = "direktor"
	elif ust != "" and _zincir_model(ust, by_local) == "fable":
		rutbe = "serit"
	elif lid != "" and serit_etiketleri.has(lid):
		rutbe = "serit"
	m["rutbe"] = rutbe
	# şerit etiketi: elle > başlıkta "<X> şeridi"/"<X> lane" > (yalnız şerit rütbesi) başlıktan tahmin
	var etiket := ""
	var kaynak := ""
	if lid != "" and serit_etiketleri.has(lid):
		etiket = String(serit_etiketleri[lid])
		kaynak = "kullanici"
	else:
		for t in [_s(b.get("baslik", "")), _s(m.get("title", ""))]:
			etiket = serit_basliktan(t)
			if etiket != "":
				kaynak = "baslik"
				break
		if etiket == "" and rutbe == "serit":
			var t2 := _s(b.get("baslik", ""))
			etiket = serit_tahmin(t2 if t2 != "" else _s(m.get("title", "")), katad)
			if etiket != "":
				kaynak = "tahmin"
	m["serit"] = etiket
	m["serit_kaynak"] = kaynak


func _zincir_model(l: String, by_local: Dictionary) -> String:
	if by_local.has(l) and String(by_local[l]["m"].get("model", "")) != "":
		return String(by_local[l]["m"]["model"])
	return _s(_local_bilgi.get(l, {}).get("model", ""))


## İki halka aynı projede mi? İkisi de katta: kat adı. Değilse proje yolu (eşit ya da biri ötekinin alt klasörü) ya da yolun kat adı.
func _ayni_proje(kat_a: String, yol_a: String, kat_b: String, yol_b: String) -> bool:
	if kat_a != "" and kat_b != "":
		return kat_a == kat_b
	var pa := yol_a.replace("\\", "/").to_lower().trim_suffix("/")
	var pb := yol_b.replace("\\", "/").to_lower().trim_suffix("/")
	if pa != "" and pb != "" and (pa == pb or pa.begins_with(pb + "/") or pb.begins_with(pa + "/")):
		return true
	if kat_a != "" and yol_b != "" and _kat_adi(yol_b) == kat_a:
		return true
	if kat_b != "" and yol_a != "" and _kat_adi(yol_a) == kat_b:
		return true
	return false


static var _rx_serit: RegEx
static var _rx_surum: RegEx


## Başlıkta "<X> şeridi" / "<X> lane" -> X (ör. "FF Oynanış şeridi: v99 …" -> "Oynanış"); yoksa "".
static func serit_basliktan(t: String) -> String:
	if t == "":
		return ""
	if _rx_serit == null:
		_rx_serit = RegEx.create_from_string("([\\p{L}\\p{N}][\\p{L}\\p{N}&+-]*)\\s+(?:şeridi|Şeridi|ŞERİDİ|lane|Lane|LANE)(?![\\p{L}\\p{N}])")   # dil: yok (desen)
	var e := _rx_serit.search(t)
	if e == null:
		return ""
	return e.get_string(1).substr(0, SERIT_MAX)


## Şerit rütbeli müdürün başlığından kısa rol: proje öneki (FF, Fluff Frenzy, Overtime, kat adı) ve sürüm (vNN) atılır,
## ":" öncesi ilk 2 sözcük, ≤ 14 karakter (2 sözcük sığmazsa ilki).
static func serit_tahmin(t: String, katad: String) -> String:
	if _rx_surum == null:
		_rx_surum = RegEx.create_from_string("(?<![\\p{L}\\p{N}])[vV]\\d+(?:[.,]\\d+)*[a-z]?(?![\\p{L}\\p{N}])")
	var s := _rx_surum.sub(Yazi.duz(t), "", true)
	var onek: Array = SERIT_ONEKLER.duplicate()
	for w in katad.to_lower().split(" ", false):
		onek.append(w)
	var degisti := true
	while degisti:
		var s2 := s.strip_edges().lstrip(":-—–·|/,.").strip_edges()
		var ilk := s2.get_slice(" ", 0)
		if ilk != "" and ilk.to_lower().rstrip(":,") in onek:
			s2 = s2.substr(ilk.length())
		degisti = s2 != s
		s = s2
	var c := s.find(":")
	if c >= 0:
		s = s.substr(0, c)
	var sz := s.split(" ", false)
	if sz.is_empty():
		return ""
	var noktalama := ",.;:!?—–-·|/()\"'"
	var iki := " ".join(sz.slice(0, 2)).strip_edges().rstrip(noktalama)
	if iki.length() <= SERIT_MAX:
		return iki
	return String(sz[0]).rstrip(noktalama).substr(0, SERIT_MAX)


## Elle şerit etiketi (kullanıcı katmanı `serit_etiketleri`; ayarlar.json'a yazılmaz). Boş etiket = kaydı sil.
static func serit_kaydet(local_id: String, etiket: String) -> void:
	if local_id == "":
		return
	var e := etiket.strip_edges()
	AyarKaynak.kullanici_yaz("serit_etiketleri", local_id, null if e == "" else e)
