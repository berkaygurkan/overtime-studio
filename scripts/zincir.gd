class_name Zincir
## v10.2: üretim zinciri görünüm yardımcıları (saf, saat parametreyle). Alanlar okuyucuda üretilir (VERI_SOZLESMESI.md v10.2):
## ust, ust_mid, ust_baslik, kok, derinlik, ata, rutbe (direktor|serit|""), serit, serit_kaynak, cocuk_say, torun_etkin.

const GUN := 86400.0
const DEVIR_ESIK := 7200.0   # işi devretmiş (çocuklu) sıradan halka bu kadar sessizse arşive


## Katta doğrudan bu local_id'den başlatılmış müdürler (last_active azalan).
static func cocuklar(kat: Dictionary, local_id: String) -> Array:
	var out: Array = []
	if local_id == "":
		return out
	for m in kat.get("managers", []):
		if String(m.get("ust", "")) == local_id:
			out.append(m)
	out.sort_custom(func(a, b): return float(a.get("last_active", 0.0)) > float(b.get("last_active", 0.0)))
	return out


## Arşive (katlanmış listeye) gider mi? Direktör asla; etkin müdür ya da etkin torunlu halka asla.
## idle/away ve: 1 günden eski sessiz (şerit dahil) YA DA sıradan halka (rütbesiz) işi devretmiş (çocuklu) ve 2 saatten eski sessiz.
static func arsivde_mi(m: Dictionary, simdi: float) -> bool:
	if not (String(m.get("state", "")) in ["idle", "away"]):
		return false
	var r := String(m.get("rutbe", ""))
	if r == "direktor" or bool(m.get("torun_etkin", false)):
		return false
	var yas := simdi - float(m.get("last_active", 0.0))
	if yas > GUN:
		return true
	return r == "" and int(m.get("cocuk_say", 0)) > 0 and yas > DEVIR_ESIK


## {direktorler, seritler, calisan_isci (working işçi sayısı), arsiv, gorunen (arşivde olmayanlar)}; diziler kat sırasıyla.
static func ozet(kat: Dictionary, simdi: float) -> Dictionary:
	var o := {"direktorler": [], "seritler": [], "calisan_isci": 0, "arsiv": [], "gorunen": []}
	for m in kat.get("managers", []):
		var r := String(m.get("rutbe", ""))
		if r == "direktor":
			o["direktorler"].append(m)
		elif r == "serit":
			o["seritler"].append(m)
		for w in m.get("workers", []):
			if String(w.get("state", "")) == "working":
				o["calisan_isci"] += 1
		if String(m.get("state", "")) == "away" or arsivde_mi(m, simdi):   # v10.7: away müdür görünen sayılmaz (ofis ile aynı)
			o["arsiv"].append(m)
		else:
			o["gorunen"].append(m)
	return o


## Kök'ten m'ye müdür dizisi (m dahil); katta olmayan halka atlanır.
static func yol(kat: Dictionary, m: Dictionary) -> Array:
	var by := {}
	for x in kat.get("managers", []):
		var l := String(x.get("local_id", ""))
		if l != "" and not by.has(l):
			by[l] = x
	var out: Array = []
	for l in m.get("ata", []):
		if by.has(String(l)):
			out.append(by[String(l)])
	out.append(m)
	return out


# ---------------------------------------------------------------- v10.3 token defteri / brifing (saf; sözlük döner)
const SERIT_DIREKTOR := "direktor"   # token_serit/brifing'de direktör satırının anahtarı
const SERIT_DIGER := "diger"         # hiçbir şeride bağlanamayan müdürler


## Müdürün şerit anahtarı: direktör -> SERIT_DIREKTOR; kendi `serit`'i ya da (ata zincirinde en yakın) katta olan bir atanın `serit`'i; yoksa SERIT_DIGER.
static func serit_anahtari(kat: Dictionary, m: Dictionary) -> String:
	if String(m.get("rutbe", "")) == "direktor":
		return SERIT_DIREKTOR
	if String(m.get("serit", "")) != "":
		return String(m["serit"])
	var by := {}
	for x in kat.get("managers", []):
		var l := String(x.get("local_id", ""))
		if l != "" and not by.has(l):
			by[l] = x
	var ata: Array = m.get("ata", [])
	for i in range(ata.size() - 1, -1, -1):
		var u = by.get(String(ata[i]))
		if u != null and String(u.get("rutbe", "")) != "direktor" and String(u.get("serit", "")) != "":
			return String(u["serit"])
	return SERIT_DIGER


## Şerit başına token: {serit: {token, pay}}. token_oturum = Puantaj.token_gun/aralik(...)["oturum"] (müdür id -> {token, ...}; token = müdür + işçileri).
## Yalnız bu kattaki müdürler sayılır; pay = token / kat toplamı (0–1). Tokenı 0 olan şerit de satır olarak gelir (pay 0).
static func token_serit(kat: Dictionary, token_oturum: Dictionary) -> Dictionary:
	var out := {}
	var top := 0
	for m in kat.get("managers", []):
		var k := serit_anahtari(kat, m)
		if not out.has(k):
			out[k] = {"token": 0, "pay": 0.0}
		var t := int(token_oturum.get(String(m.get("id", "")), {}).get("token", 0))
		out[k]["token"] += t
		top += t
	for k in out:
		out[k]["pay"] = float(out[k]["token"]) / float(top) if top > 0 else 0.0
	return out


## E5 brifing: {serit: {teslim, tur, token, bekleyen:[müdür adı]}}.
## teslim = o gün biten işçi (Puantaj token_oturum[mid].teslim, gün boyu kesin); tur = o gün son hareketi olan işçilerin ek turları toplamı
## (Σ tur_say − 1; okuyucunun işçi penceresindekiler: biten işçi masada 3 saat kalır, yani gün içi alt sınır); token = token_serit ile aynı;
## bekleyen = state "waiting" müdürlerin adı (`ad`, yoksa `title`). gun_bas/gun_bit: yerel gün sınırı (unix sn, Puantaj.gun_epoch).
static func brifing(kat: Dictionary, token_oturum: Dictionary, gun_bas: float, gun_bit: float) -> Dictionary:
	var out := {}
	for m in kat.get("managers", []):
		var k := serit_anahtari(kat, m)
		if not out.has(k):
			out[k] = {"teslim": 0, "tur": 0, "token": 0, "bekleyen": []}
		var o: Dictionary = out[k]
		var to: Dictionary = token_oturum.get(String(m.get("id", "")), {})
		o["teslim"] += int(to.get("teslim", 0))
		o["token"] += int(to.get("token", 0))
		for w in m.get("workers", []):
			var la := float(w.get("last_active", 0.0))
			if la >= gun_bas and la < gun_bit:
				o["tur"] += maxi(0, int(w.get("tur_say", 1)) - 1)
		if String(m.get("state", "")) == "waiting":
			var ad := String(m.get("ad", ""))
			(o["bekleyen"] as Array).append(ad if ad != "" else String(m.get("title", "")))
	return out
