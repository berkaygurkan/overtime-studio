class_name Yogunluk
extends RefCounted
## Ofis yoğunluğu (v8 A2): her Okuyucu.tara() sonucuyla besle(veri, simdi_sn) çağrılır.
## Ham puan = etkin müdür × 15 + çalışan işçi × 10 + dakikadaki araç çağrısı × 2 + bekleyen × 5, 0–100'e kırpılır.
## Üstel yumuşatma (TAU = 10 sn, ~30 sn'de oturur). Şirket başına ve bütün plaza için ayrı.
## Araç çağrısı: işçide tool_count farkları (son 120 sn), müdürde Okuyucu'nun "arac_ts" zaman damgaları (son 120 sn).
## besle() "rekor" olaylarını döndürür: uygulama ≥ 120 sn açık + eşzamanlı ≥ 3 + gün rekoru geçildi.

const TAU := 10.0
const PENCERE := 120.0
const REKOR_ACILIS := 120.0
const REKOR_MIN := 3
const ESIKLER := [10.0, 40.0, 75.0]
const SEVIYELER := ["sakin", "normal", "yogun", "haldir"]

var tz_sn := 0.0                         ## gün sınırı için yerel saat farkı (Puantaj ile aynı olmalı)
var _puan := {}                          ## şirket -> yumuşatılmış puan
var _plaza := -1.0                       ## yumuşatılmış plaza puanı (<0: henüz yok)
var _ham_plaza := 0.0
var _son_t := -1.0
var _ilk_t := -1.0
var _gecmis := {}                        ## işçi kimliği -> [[t, tool_count], ...]
var _eszaman := 0
var _rekor := 0
var _rekor_gun := ""
var _simdi_unix := 0.0
var _sayac := {"calisan_mudur": 0, "calisan_isci": 0, "bekleyen": 0, "arac_dk": 0.0}


static func seviye(puan: float) -> String:
	for i in ESIKLER.size():
		if puan < float(ESIKLER[i]):
			return SEVIYELER[i]
	return SEVIYELER[3]


## Ham puan (kırpılmış).
static func ham_puan(mudur: int, isci: int, arac_dk: float, bekleyen: int) -> float:
	return clampf(mudur * 15.0 + isci * 10.0 + arac_dk * 2.0 + bekleyen * 5.0, 0.0, 100.0)


func puan_plaza() -> float:
	return maxf(_plaza, 0.0)


func puan(sirket: String) -> float:
	return float(_puan.get(sirket, 0.0))


func seviye_plaza() -> String:
	return seviye(puan_plaza())


func seviye_sirket(sirket: String) -> String:
	return seviye(puan(sirket))


func sirketler() -> Array:
	return _puan.keys()


## Anlık çalışan müdür + işçi sayısı (bütün plaza).
func eszaman() -> int:
	return _eszaman


func gun_rekoru() -> int:
	return _rekor


## Günün rekorunu dışarıdan tohumla (ör. Puantaj.bugun().rekor_eszaman): açılışta eski rekor geçilmeden olay çıkmasın.
func rekor_ata(n: int, gun_anahtari := "") -> void:
	_rekor = n
	if gun_anahtari != "":
		_rekor_gun = gun_anahtari


## 22:00–08:00 arası ve plaza puanı > 10 (son beslenen zamana göre, yerel saat).
func gece() -> bool:
	var saat := int(fposmod(_simdi_unix + tz_sn, 86400.0) / 3600.0)
	return (saat >= 22 or saat < 8) and puan_plaza() > 10.0


func ozet() -> Dictionary:
	return {"plaza": puan_plaza(), "seviye": seviye_plaza(), "eszaman": _eszaman, "gece": gece(), "rekor": _rekor,
		"mudur": _sayac["calisan_mudur"], "isci": _sayac["calisan_isci"], "bekleyen": _sayac["bekleyen"], "arac_dk": _sayac["arac_dk"]}


## Her tara() sonucuyla çağrılır. simdi_sn: tek yönlü artan saat (sn). Dönen: [{tur:"rekor", sayi, zaman, metin}].
func besle(veri: Dictionary, simdi_sn: float) -> Array:
	var now := float(veri.get("now", simdi_sn))
	_simdi_unix = now
	if _ilk_t < 0.0:
		_ilk_t = simdi_sn
	var dt := 0.0 if _son_t < 0.0 else maxf(0.0, simdi_sn - _son_t)
	var hepsi := {"m": 0, "w": 0, "b": 0, "a": 0.0}
	var sirket_ham := {}
	var gorulen_isci := {}
	for f in veri.get("floors", []):
		var ad := String(f.get("name", f.get("key", "")))
		var k := {"m": 0, "w": 0, "b": 0, "a": 0.0}
		for m in f.get("managers", []):
			var st := String(m.get("state", ""))
			if st == "working":
				k["m"] += 1
			elif st == "waiting":
				k["b"] += 1
			var at = m.get("arac_ts", [])
			if at is Array:
				var n := 0
				for t in at:
					if float(t) > now - PENCERE and float(t) <= now + 1.0:
						n += 1
				k["a"] += n / (PENCERE / 60.0)
			for w in m.get("workers", []):
				if String(w.get("state", "")) == "working":
					k["w"] += 1
				var wid := String(w.get("id", ""))
				if wid != "":
					gorulen_isci[wid] = true
					k["a"] += _isci_arac_dk(wid, simdi_sn, int(w.get("tool_count", 0)))
		sirket_ham[ad] = k
		for x in ["m", "w", "b", "a"]:
			hepsi[x] += k[x]
	for id in _gecmis.keys():
		if not gorulen_isci.has(id):
			_gecmis.erase(id)
	var yeni := {}
	var alfa := 1.0 - exp(-dt / TAU)
	for ad in sirket_ham:
		var k: Dictionary = sirket_ham[ad]
		var ham := ham_puan(int(k["m"]), int(k["w"]), float(k["a"]), int(k["b"]))
		yeni[ad] = ham if not _puan.has(ad) else float(_puan[ad]) + (ham - float(_puan[ad])) * alfa
	_puan = yeni
	_ham_plaza = ham_puan(int(hepsi["m"]), int(hepsi["w"]), float(hepsi["a"]), int(hepsi["b"]))
	_plaza = _ham_plaza if _plaza < 0.0 else _plaza + (_ham_plaza - _plaza) * alfa
	_son_t = simdi_sn
	_sayac = {"calisan_mudur": hepsi["m"], "calisan_isci": hepsi["w"], "bekleyen": hepsi["b"], "arac_dk": hepsi["a"]}
	_eszaman = int(hepsi["m"]) + int(hepsi["w"])
	# rekor
	var olaylar: Array = []
	var gun := Time.get_date_string_from_unix_time(int(floorf(now + tz_sn)))
	if gun != _rekor_gun:
		_rekor_gun = gun
		_rekor = 0
	if _eszaman > _rekor:
		var gecerli := simdi_sn - _ilk_t >= REKOR_ACILIS and _eszaman >= REKOR_MIN
		_rekor = _eszaman
		if gecerli:
			olaylar.append({"tur": "rekor", "sayi": _eszaman, "zaman": now, "simdi": now, "metin": Dil.t("Yeni rekor: %d iş aynı anda!") % _eszaman})
	return olaylar


## İşçinin son 120 sn'deki araç çağrısı hızı (çağrı/dk). Örnekler [t, tool_count].
func _isci_arac_dk(wid: String, t: float, sayi: int) -> float:
	var g: Array = _gecmis.get(wid, [])
	g.append([t, sayi])
	while g.size() > 1 and t - float(g[0][0]) > PENCERE:
		g.pop_front()
	_gecmis[wid] = g
	var eski: Array = g[0]
	var gecen := t - float(eski[0])
	if gecen < 5.0:
		return 0.0
	return maxf(0.0, float(sayi - int(eski[1]))) / (maxf(gecen, 30.0) / 60.0)
