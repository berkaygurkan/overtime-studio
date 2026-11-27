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
		if arsivde_mi(m, simdi):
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
