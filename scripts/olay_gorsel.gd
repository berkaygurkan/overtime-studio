class_name OlayGorsel
extends RefCounted
## v8b: Olay anı görünür (TASARIM_V8B_OLAY_GORSELI.md). Plaza (kat yanıp sönmesi, balon, rozet) ve şerit (yanıp sönme, sol blok rozeti, sayaç)
## aynı durumu paylaşır: bu sınıf yalnız ZAMAN/DURUM tutar, çizim sahne_plaza.gd ve serit.gd'dedir.
## Saat: simdi_ms() (test: sahte_ms >= 0 ise o). Tüm süreler bu saate göre yaş (msec) olarak hesaplanır.
## Renk dili (her yerde aynı): bekliyor #F5B83D · bitti #4CC38A · gun_sonu / rekor #A78BFA. Renk yanında HER ZAMAN simge + metin.

const RENK_BEKLIYOR := Color("f5b83d")
const RENK_BITTI := Color("4cc38a")
const RENK_OZET := Color("a78bfa")
const TURLER := ["bekliyor", "bitti", "gun_sonu", "rekor"]     ## görsel olay üreten türler (işçi bitti / takıldı eski kart yolunda kalır)
const FLASH_SN := 0.35          ## açık / kapalı süresi
const FLASH_ADET := 3
const HIZLI_SN := 3.0           ## yanıp sönme penceresi: bu sürede hızlı çizim, sonrası ≤ 5 fps
const BALON_SN := 10.0
const BITTI_SN := 60.0
const NABIZ_SN := 4.0
const GLOBAL_SN := 12.0         ## kat bağı olmayan (gun_sonu / rekor) kayıt ömrü

static var sahte_ms := -1       ## test: >= 0 ise saat budur

static func simdi_ms() -> int:
	return sahte_ms if sahte_ms >= 0 else Time.get_ticks_msec()

static func renk(tur: String) -> Color:
	match tur:
		"bekliyor": return RENK_BEKLIYOR
		"bitti": return RENK_BITTI
		"gun_sonu", "rekor": return RENK_OZET
	return Color("aab3c4")

## Renk + simge + metin üçlüsü: simge Yazi.ikon adı, etiket kısa büyük harf.
static func simge(tur: String) -> String:
	match tur:
		"bekliyor": return "kum"
		"bitti": return "tik"
	return "yildiz"

static func etiket(tur: String) -> String:
	match tur:
		"bekliyor": return Dil.t("BEKLİYOR")
		"bitti": return Dil.t("BİTTİ")
		"gun_sonu": return Dil.t("ÖZET")
		"rekor": return Dil.t("REKOR")
	return ""

## Türkçe ilgi eki: "Max'in", "Geronimo'nun", "Morgan'ın". Okunuşu İngilizce adlar tabloda.
const _EK_TABLO := {"max": "in", "sam": "in", "pip": "in", "iris": "in", "felix": "in", "ruby": "nin", "ada": "nın", "otto": "nun", "juno": "nun", "milo": "nun", "vera": "nın", "geronimo": "nun", "morgan": "ın", "müdür": "ün"}   # dil: yok

static func tamlama(ad: String) -> String:
	var a := ad if ad != "" else Dil.t("Müdür")
	if Dil.en_mi():
		return "%s's" % a   # İngilizce iyelik
	var ek := String(_EK_TABLO.get(a.to_lower(), ""))
	if ek == "":
		var ses := "aıoueiöü"   # dil: yok
		var son := ""
		for i in range(a.length() - 1, -1, -1):
			var ch := a.substr(i, 1).to_lower()
			if ch in ses:
				son = ch
				break
		var harf := {"a": "ı", "ı": "ı", "o": "u", "u": "u", "e": "i", "i": "i", "ö": "ü", "ü": "ü"}   # dil: yok
		var h := String(harf.get(son, "i"))
		var unlu_son := a.substr(a.length() - 1, 1).to_lower() in ses
		ek = ("n" + h) if unlu_son else (h + "n")
	return "%s'%s" % [a, ek]

# ---------------------------------------------------------------- durum
var kayitlar: Dictionary = {}     ## anahtar -> {tur, mid, kat, ad, soru, ozet, t0, goruldu, global}
var degisim := 0                  ## her ekleme/silmede artar
var _son_g := 0

## Hepsini sil (test / sıfırlama); çizenler değişimi görür.
func sifirla() -> void:
	kayitlar.clear()
	degisim += 1

func bos() -> bool:
	return kayitlar.is_empty()

## Olay geldi (app, türü ayarda açıksa çağırır). Yalnız TURLER işlenir; true: görsel kayıt yapıldı.
func ekle(e: Dictionary, simdi := -1) -> bool:
	var tur := String(e.get("tur", ""))
	if not tur in TURLER:
		return false
	var t0 := simdi if simdi >= 0 else simdi_ms()
	var k := {"tur": tur, "mid": String(e.get("mid", "")), "kat": String(e.get("kat", "")), "ad": String(e.get("ad", "")), "t0": t0, "goruldu": false, "global": false,
		"soru": Yazi.duz(String(e.get("soru", ""))), "ozet": Yazi.ilk_cumle(Yazi.duz(String(e.get("recap", "")))), "yedek": Yazi.duz(String(e.get("guncel_is", ""))), "metin": String(e.get("metin", ""))}
	var anahtar := String(k["mid"])
	if tur == "gun_sonu" or tur == "rekor" or anahtar == "":
		_son_g += 1
		anahtar = "g%d" % _son_g
		k["global"] = true
	kayitlar[anahtar] = k
	degisim += 1
	return true

## Balon metni: "Geronimo · Seni bekliyor: <soru ≤60>" / "Max'in işi bitti: <özet ≤60>" / gun_sonu, rekor: olay metni.
static func balon_metni(k: Dictionary) -> String:
	var ad := String(k.get("ad", ""))
	match String(k.get("tur", "")):
		"bekliyor":
			var s := String(k.get("soru", ""))
			if s == "":
				s = String(k.get("yedek", ""))
			return Dil.t("%s · Seni bekliyor: %s") % [ad if ad != "" else Dil.t("Müdür"), Yazi.kisalt_sozcuk(s, 59)]
		"bitti":
			var r := String(k.get("ozet", ""))
			if r == "":
				r = String(k.get("yedek", ""))
			return Dil.t("%s işi bitti: %s") % [tamlama(ad), Yazi.kisalt_sozcuk(r, 59)]
		"gun_sonu":
			return String(k.get("metin", "")).trim_prefix(Olaylar.gun_sonu_onek())
	return String(k.get("metin", Dil.t("Yeni rekor!")))

static func yas_sn(k: Dictionary, simdi: int) -> float:
	return float(simdi - int(k["t0"])) / 1000.0

## Yanıp sönme: 0,35 sn açık / 0,35 sn kapalı, 3 kez (t = 0,2 açık · 0,55 kapalı · 0,9 açık).
static func flash_acik(k: Dictionary, simdi: int) -> bool:
	var t := yas_sn(k, simdi)
	if t < 0.0 or t >= FLASH_SN * 2.0 * float(FLASH_ADET):
		return false
	return int(t / FLASH_SN) % 2 == 0

static func hizli(k: Dictionary, simdi: int) -> bool:
	return yas_sn(k, simdi) < HIZLI_SN

static func balon_acik(k: Dictionary, simdi: int) -> bool:
	return yas_sn(k, simdi) < BALON_SN

## Kalıcı rozet: bekliyor (veri senkronu silene dek), bitti (60 sn ya da görüldü). Kat bağı olmayan kayıtlarda rozet yok.
static func rozet_acik(k: Dictionary, simdi: int) -> bool:
	if bool(k.get("global", false)):
		return false
	if String(k["tur"]) == "bitti":
		return not bool(k["goruldu"]) and yas_sn(k, simdi) < BITTI_SN
	return String(k["tur"]) == "bekliyor"

## Rozet nabzı: her 4 sn'de 0,5 sn'lik yumuşak atış (0..1).
static func nabiz(k: Dictionary, simdi: int) -> float:
	var f := fmod(yas_sn(k, simdi), NABIZ_SN)
	if f > 0.5:
		return 0.0
	return sin(f / 0.5 * PI)

## Süresi dolanları sil. Silinen varsa true.
func temizle(simdi := -1) -> bool:
	var n := simdi if simdi >= 0 else simdi_ms()
	var sil: Array = []
	for a in kayitlar:
		var k: Dictionary = kayitlar[a]
		var t := yas_sn(k, n)
		if bool(k["global"]):
			if t >= GLOBAL_SN:
				sil.append(a)
		elif String(k["tur"]) == "bitti":
			if t >= BITTI_SN or bool(k["goruldu"]):
				sil.append(a)
	for a in sil:
		kayitlar.erase(a)
	if not sil.is_empty():
		degisim += 1
	return not sil.is_empty()

## Veri senkronu: bekliyor kaydı, müdür artık waiting değilse (ya da Boşver / kayıp) söner.
func veri(d: Dictionary) -> void:
	var bek := {}
	var var_mi := {}
	for f in d.get("floors", []):
		for m in f.get("managers", []):
			var mid := String(m.get("id", ""))
			var_mi[mid] = true
			if String(m.get("state", "")) == "waiting" and not bool(m.get("bosverildi", false)):
				bek[mid] = true
	var sil: Array = []
	for a in kayitlar:
		var k: Dictionary = kayitlar[a]
		if bool(k["global"]):
			continue
		if String(k["tur"]) == "bekliyor" and not bek.has(String(k["mid"])):
			sil.append(a)
		elif String(k["tur"]) == "bitti" and not var_mi.has(String(k["mid"])):
			sil.append(a)
	for a in sil:
		kayitlar.erase(a)
	if not sil.is_empty():
		degisim += 1

## Üstüne gelinen / tıklanan müdürlerin bitti rozeti "görüldü" sayılır ve söner.
func goruldu(mid_listesi: Array) -> bool:
	var s := false
	for mid in mid_listesi:
		var k = kayitlar.get(String(mid), null)
		if k != null and String(k["tur"]) == "bitti" and not bool(k["goruldu"]):
			k["goruldu"] = true
			s = true
	if s:
		degisim += 1
	return s

func kayit_of(mid: String) -> Dictionary:
	var k = kayitlar.get(mid, null)
	return k if k != null else {}

## Aktif rozet sayıları: {"bekliyor": n, "bitti": m}.
func sayilar(simdi := -1) -> Dictionary:
	var n := simdi if simdi >= 0 else simdi_ms()
	var s := {"bekliyor": 0, "bitti": 0}
	for a in kayitlar:
		var k: Dictionary = kayitlar[a]
		if rozet_acik(k, n):
			s[String(k["tur"])] = int(s[String(k["tur"])]) + 1
	return s

## Şerit sayacı metni (mantıksal): "⏳2 ✓1" (yalnız sıfırdan büyük parçalar). Çizim simgeyi vektörle yapar (fontta emoji yok).
func sayac_metni(simdi := -1) -> String:
	var s := sayilar(simdi)
	var p: Array = []
	if int(s["bekliyor"]) > 0:
		p.append("⏳%d" % int(s["bekliyor"]))
	if int(s["bitti"]) > 0:
		p.append("✓%d" % int(s["bitti"]))
	return " ".join(p)

## Hızlı çizim gerekiyor mu (yanıp sönme penceresi içinde bir kayıt var).
func hizli_mi(simdi := -1) -> bool:
	var n := simdi if simdi >= 0 else simdi_ms()
	for a in kayitlar:
		if hizli(kayitlar[a], n):
			return true
	return false

## En yeni kayıt (şerit yanıp sönmesi için): en küçük yaş.
func en_yeni(simdi := -1) -> Dictionary:
	var n := simdi if simdi >= 0 else simdi_ms()
	var en := {}
	var en_yas := 1e18
	for a in kayitlar:
		var y := yas_sn(kayitlar[a], n)
		if y < en_yas:
			en_yas = y
			en = kayitlar[a]
	return en

## Çizim imzası: kayıtların görünür durumu (yanıp sönme açık/kapalı, balon, rozet, nabız atışı). Değişince çizenler yeniden çizer;
## değişmedikçe (boşta) hiç çizim yok: yanıp sönme penceresinde yalnız geçişlerde, sonrasında yalnız rozet nabzında (≤ 5 fps).
func imza(simdi := -1) -> String:
	var n := simdi if simdi >= 0 else simdi_ms()
	var s := PackedStringArray()
	for a in kayitlar:
		var k: Dictionary = kayitlar[a]
		s.append("%s:%d%d%d%d" % [a, int(flash_acik(k, n)), int(balon_acik(k, n)), int(rozet_acik(k, n)), int(nabiz(k, n) > 0.0)])
	return ",".join(s)
