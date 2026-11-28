class_name MaketTema
extends RefCounted
## v9.2 A3: şirket -> maket teması seçimi. Sıra: OFIS_TEMA (test, hepsine) -> kullanıcı/ayar "temalar" {şirket: tema} -> kod içi varsayılan -> anahtar sözcük tahmini.
## Tahmin (şirket adı + proje klasörü SON ADI; sözcük başı eşleşir): oyun/game -> atari, web/site -> monitor, mobil/app -> telefon, yoksa tahta.

const TEMALAR := ["bilardo", "pelus", "tezgah", "takvim", "plaza", "disli", "atari", "monitor", "telefon", "tahta"]
const VARSAYILAN := {
	"Chalk & Felt": "bilardo", "Fluff Frenzy": "pelus", "MarketSuite": "tezgah", "Uğrak": "takvim", "Overtime Studio": "plaza",   # dil: yok
	"Makine": "disli", "Başka": "monitor", "Serbest Masa": "monitor", "Ortak Ofis": "tahta",   # dil: yok
}

static var ayar: Dictionary = {}        ## şirket -> tema (res://ayarlar.json + kullanıcı ayarı)
static var _okundu := false
static var zorla := ""                  ## test: tüm şirketlere bu tema (app.maket_zorla)


static var _ayar_surum := -1

static func yukle(yeniden := false) -> void:
	if _ayar_surum != AyarKaynak.surum:   # v9.6: arayüzden tema seçildi
		_ayar_surum = AyarKaynak.surum
		yeniden = true
	if _okundu and not yeniden:
		return
	_okundu = true
	ayar = {}
	for yol in AyarKaynak.dosyalar():
		if not FileAccess.file_exists(yol):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(yol))
		if d is Dictionary and d.get("temalar") is Dictionary:
			for k in d["temalar"]:
				ayar[String(k)] = String(d["temalar"][k])


static func sec(sirket: String, yol := "") -> String:
	yukle()
	var z := OS.get_environment("OFIS_TEMA")
	if zorla in TEMALAR:
		return zorla
	if z in TEMALAR:
		return z
	var t := String(ayar.get(sirket, VARSAYILAN.get(sirket, "")))
	if t in TEMALAR:
		return t
	return tahmin(sirket, yol)


static func tahmin(sirket: String, yol: String) -> String:
	var klasor := yol.replace("\\", "/").trim_suffix("/").get_file()
	var metin := (sirket + " " + klasor).to_lower()
	var parcalar: Array = []
	var s := ""
	for i in metin.length():
		var ch := metin[i]
		if ch.to_lower() != ch.to_upper() or ch.is_valid_int():
			s += ch
		else:
			if s != "":
				parcalar.append(s)
			s = ""
	if s != "":
		parcalar.append(s)
	for kural in [[["oyun", "game"], "atari"], [["web", "site"], "monitor"], [["mobil", "app"], "telefon"]]:
		for p in parcalar:
			for on in kural[0]:
				if String(p).begins_with(on):
					return String(kural[1])
	return "tahta"
