class_name Olaylar
extends RefCounted
## Ardışık tara() sonuçlarından bildirim olayı üretir (TASARIM_V4 §3c, v7: yanlış "bitti" bildirimleri kaldırıldı).
##  müdür "bekliyor": tur bitti + SON turda wrap_up ask (soru) var + çalışan işçi YOK
##  müdür "bitti":    tur bitti + SON tur wrap_up ile kapandı + çalışan işçi YOK + plan varsa tamamı completed + soru yok
##  Son tur bir görev bildirimiyle (task-notification / alt ajan teslimi) başladı ve wrap_up içermiyorsa HİÇBİR bildirim yok (ara tur).
##  v10.4.1: başlattığı bir oturum hâlâ etkinse (zincir torun_etkin) "bitti" yok; aynı müdürün bir önceki "bitti"siyle aynı metin tekrar bildirilmez;
##  origin'siz ve başında <system-reminder> blokları olan alt ajan teslimi / oturum mesajı da görev turu sayılır (Okuyucu._gorev_mi).
##  v10.5.1: olay tetikli (görev bildirimi / peer / alt oturum olayı) wrap_up'sız tur: bekleyen araç/arka plan işi ve çalışan işçi yok ve tur
##  OLAY_TUR_SESSIZ (3 dk) yeni satırsız durduysa bildirilir — metin soru (Okuyucu.metin_sorusu, örtük dahil) ise "bekliyor", değilse "bitti" (torun_etkin varsa yok).
##  Doğrulama gecikmesi: koşul sağlanınca dogrulama_sn (20) bekle; bu sürede müdür yeniden çalışır ya da yeni işçi açılırsa iptal.
##  işçi working -> done : "isci_bitti" · işçi working -> stale : "takildi"  (varsayılan kapalı)
## İlk karsilastir() çağrısı yalnız tabanı kaydeder (açılışta var olan durumlar için olay yok). Aynı olay iki kez üretilmez.

const OLAY_TUR_SESSIZ := 180.0   ## v10.5.1: olay tetikli wrap_up'sız turun "durdu" sayılması için en az sessizlik (sn)
const OLAY_TUR_EN_ESKI := 1800.0  ## v10.5.1: bundan eski olay turu bildirilmez (alt oturum saatler sonra durunca eski tur için gecikmiş "bitti" çıkmasın)
const TURLER := ["bekliyor", "bitti", "isci_bitti", "takildi", "gun_sonu", "rekor"]

var dogrulama_sn := 20.0
var _onceki := {}          ## işçi kimlik -> durum  ("w:<id>")
var _taban := false
var _uretilen := {}        ## tekrar bastırma (işçi olayları)
var _gorulen := {}         ## müdür bildirim anahtarları (tur|mid|last_active): görüldü ya da yayımlandı
var _bekleyen := {}        ## anahtar -> {tur, mid, t0, bilgi}: doğrulama bekleyen adaylar
var _son_bitti := {}       ## v10.4.1: mid -> son yayımlanan "bitti" metni (aynı metin ikinci kez bildirilmez)

func sifirla() -> void:
	_onceki = {}
	_taban = false
	_uretilen = {}
	_gorulen = {}
	_bekleyen = {}
	_son_bitti = {}

func bekleyen_say() -> int:
	return _bekleyen.size()

## Bu müdür şu an bir bildirimi hak ediyor mu: "bekliyor" | "bitti" | "" (saf; testler çağırır).
## simdi: veri "now" (sn); verilmezse olay tetikli wrap_up'sız tur kuralı (v10.5.1) uygulanmaz.
static func bildirim_turu(m: Dictionary, simdi := -1.0) -> String:
	if bool(m.get("bosverildi", false)):
		return ""
	if bool(m.get("ask_bekliyor", false)) and String(m.get("state", "")) == "waiting":   # v9.3: seçenekli soru (AskUserQuestion) açık
		return "bekliyor"
	if bool(m.get("bekleyen_arac", false)):
		return ""
	var st := String(m.get("state", ""))
	if not bool(m.get("tur_bitti", st != "working")):
		return ""
	for w in m.get("workers", []):
		if String(w.get("state", "")) == "working":
			return ""
	var wrapup := bool(m.get("son_tur_wrapup", String(m.get("recap", "")) != "" or String(m.get("soru", "")) != ""))
	if not wrapup:
		# wrap_up'ı HİÇ kullanmayan oturum: tur "?" ile biten metinle kapandıysa bekliyor (v7.1). wrap_up kullanan oturumların ara turları sessiz kalır.
		if not bool(m.get("wrapup_kullanir", true)) and String(m.get("son_tur_metin_soru", "")) != "":
			return "bekliyor"
		# v9.6: İNSAN isteğine düz metinle (wrap_up'sız) cevap verip kapanan tur: soru varsa bekliyor, yoksa "cevap verdi" (bitti).
		# Görev/işçi bildirimi ara turları (son_tur_kaynak = gorev) eskisi gibi sessiz.
		if String(m.get("son_tur_kaynak", "")) == "insan" and m.has("son_tur_wrapup"):
			if String(m.get("son_tur_metin_soru", "")) != "":
				return "bekliyor"
			return "" if bool(m.get("torun_etkin", false)) else "bitti"
		# v10.5.1: görev/peer/alt oturum olayıyla başlayıp düz metinle duran tur. Ara turlar kısa sürede devam eder; 3 dk sessizlik = gerçekten durdu.
		if String(m.get("son_tur_kaynak", "")) == "gorev" and m.has("son_tur_wrapup") and simdi > 0.0 				and simdi - float(m.get("last_active", simdi)) >= OLAY_TUR_SESSIZ and simdi - float(m.get("last_active", simdi)) < OLAY_TUR_EN_ESKI:
			if String(m.get("son_tur_metin_soru", "")) != "":
				return "bekliyor"
			return "" if bool(m.get("torun_etkin", false)) else "bitti"
		return ""   # wrap_up'sız tur (görev bildirimi ara turu, işçi açıp bırakan tur) bildirim üretmez
	var soru := String(m.get("son_tur_soru", m.get("soru", "")))
	if soru != "":
		return "bekliyor"
	if int(m.get("plan_total", 0)) > 0 and int(m.get("plan_done", 0)) < int(m.get("plan_total", 0)):
		return ""
	# v10.4.1: başlattığı oturumlardan biri hâlâ çalışıyor/bekliyor (zincir torun_etkin) → iş bitmedi, "bitti" yanlış olur
	if bool(m.get("torun_etkin", false)):
		return ""
	return "bitti"

## Dönen: [{tur, kat, baslik, mid, wid, tip, model, sure, arac, durum, soru, recap, guncel_is, metin, zaman, simdi}]
## simdi_ms: test için sahte saat (msec); verilmezse Time.get_ticks_msec().
func karsilastir(veri: Dictionary, simdi_ms := -1) -> Array:
	var simdi := {}
	var olaylar: Array = []
	var now := float(veri.get("now", 0.0))
	var t := simdi_ms if simdi_ms >= 0 else Time.get_ticks_msec()
	var mevcut_mid := {}
	for f in veri.get("floors", []):
		var kat := String(f.get("name", ""))
		for m in f.get("managers", []):
			var mid := String(m.get("id", ""))
			mevcut_mid[mid] = true
			var bt := bildirim_turu(m, now)
			var anahtar := "%s|%s|%s" % [bt, mid, str(snappedf(float(m.get("last_active", 0.0)), 1.0))]
			if not _taban:
				if bt != "":
					_gorulen[anahtar] = true   # açılışta var olan durum: olay yok
			else:
				# iptal: aynı müdürün koşulu bozuldu (yeniden çalışıyor / yeni işçi) ya da başka bir duruma geçti
				for k in _bekleyen.keys():
					if String(_bekleyen[k]["mid"]) == mid and k != anahtar:
						_bekleyen.erase(k)
				if bt != "" and not _gorulen.has(anahtar) and not _bekleyen.has(anahtar):
					_bekleyen[anahtar] = {"tur": bt, "mid": mid, "t0": t, "bilgi": _bilgi(bt, m, kat, mid)}
				if _bekleyen.has(anahtar) and t - int(_bekleyen[anahtar]["t0"]) >= int(dogrulama_sn * 1000.0):
					var e: Dictionary = _bekleyen[anahtar]["bilgi"]
					_bekleyen.erase(anahtar)
					_gorulen[anahtar] = true
					# v10.4.1: aynı müdürün bir önceki "bitti"siyle aynı metin → yeni bir şey yok, bildirme
					if bt == "bitti" and String(_son_bitti.get(mid, "")) == String(e.get("metin", "")):
						pass
					else:
						if bt == "bitti":
							_son_bitti[mid] = String(e.get("metin", ""))
						e["suruyor_ts"] = Bekleme.suruyor_ts(m) if bt == "bekliyor" else 0.0   # v10.6: doğrulama süresince arka plan işi bitmiş olabilir: güncel hâl
						olaylar.append(e)
			for w in m.get("workers", []):
				var wid := String(w.get("id", ""))
				var k_w := "w:" + wid
				var d_w := String(w.get("state", ""))
				simdi[k_w] = d_w
				var ow := String(_onceki.get(k_w, ""))
				if _taban and ow == "working" and (d_w == "done" or d_w == "stale"):
					var bas := float(w.get("started", now))
					var bit := float(w.get("last_active", now))
					var bilgi := {
						"ad": String(w.get("ad", "")), "mudur_ad": String(m.get("ad", "")), "kat": kat, "baslik": String(m.get("title", "")), "mid": mid, "wid": wid,
						"tip": String(w.get("type", "")), "model": String(w.get("model", "")), "durum": d_w,
						"desc": String(w.get("desc", "")), "guncel_is": String(m.get("guncel_is", "")),
						"sure": (now - bas) if d_w == "stale" else (bit - bas),
						"arac": int(w.get("tool_count", 0)),
					}
					_ekle(olaylar, "isci_bitti" if d_w == "done" else "takildi", k_w, w, bilgi)
	# kaybolan müdürlerin adayları iptal
	for k in _bekleyen.keys():
		if not mevcut_mid.has(String(_bekleyen[k]["mid"])):
			_bekleyen.erase(k)
	if _gorulen.size() > 400:
		_gorulen.clear()
	for e in olaylar:
		e["simdi"] = now
	_onceki = simdi
	_taban = true
	return olaylar

func _bilgi(tur: String, m: Dictionary, kat: String, mid: String) -> Dictionary:
	var soru := Yazi.duz(String(m.get("son_tur_soru", m.get("soru", ""))))
	if soru == "":
		soru = Yazi.duz(String(m.get("son_tur_metin_soru", "")))
	var recap := Yazi.duz(String(m.get("recap", "")))
	var met := metin_olustur(tur, soru, recap, String(m.get("guncel_is", "")))
	if tur == "bitti" and recap == "" and not bool(m.get("son_tur_wrapup", true)):
		var sm := Yazi.ilk_cumle(Yazi.duz(String(m.get("son_mesaj", ""))))
		if sm != "":
			met = Dil.t("Cevap verdi: %s") % sm   # v9.6: düz metin cevap (wrap_up'sız insan turu)
	return {
		"tur": tur, "ad": String(m.get("ad", "")), "kat": kat, "baslik": String(m.get("title", "")), "mid": mid, "durum": String(m.get("state", "")),
		"guncel_is": String(m.get("guncel_is", "")), "soru": soru, "secenekler": m.get("secenekler", []), "recap": recap, "zaman": float(m.get("last_active", 0.0)),
		"metin": met,
		"suruyor_ts": Bekleme.suruyor_ts(m) if tur == "bekliyor" else 0.0,   # v10.6: arka planda süren iş (kartta geçen süre)
	}

## Kesin bildirim metni: "Seni bekliyor: <soru>" / "İş tamam: <recap ilk cümlesi>".
static func metin_olustur(tur: String, soru: String, recap: String, yedek: String) -> String:
	if tur == "bekliyor":
		var s := Yazi.duz(soru)
		return Dil.t("Seni bekliyor: %s") % (s if s != "" else Yazi.duz(yedek))
	var r := Yazi.ilk_cumle(recap)
	return Dil.t("İş tamam: %s") % (r if r != "" else Yazi.duz(yedek))

func _ekle(liste: Array, tur: String, kimlik: String, ogeler: Dictionary, bilgi: Dictionary) -> void:
	var anahtar := "%s|%s|%s" % [tur, kimlik, str(snappedf(float(ogeler.get("last_active", 0.0)), 1.0))]
	if _uretilen.has(anahtar):
		return
	_uretilen[anahtar] = true
	if _uretilen.size() > 400:
		_uretilen.clear()
	bilgi["tur"] = tur
	bilgi["zaman"] = float(ogeler.get("last_active", 0.0))
	liste.append(bilgi)


# ---------------------------------------------------------------- v8: gün sonu özeti
const GUN_SONU_MIN_SN := 1800.0        ## ekip süresi en az 30 dk
const GUN_SONU_SESSIZ_SN := 5400.0     ## (b) 90 dk etkinlik yok
const GUN_SONU_SAAT_A := 23.0
const GUN_SONU_SAAT_B := 18.0

## Gün sonu kararı (saf): "" | "a" (23:00 sonrası) | "b" (90 dk sessizlik + saat ≥ 18:00).
## gun: Puantaj.gun() sözlüğü; yerel_saat: 0–24; sessiz_sn: son etkinlikten beri geçen süre.
static func gun_sonu_karar(gun: Dictionary, yerel_saat: float, sessiz_sn: float, bildirildi: bool) -> String:
	if bildirildi or float(gun.get("ekip_sn", 0)) < GUN_SONU_MIN_SN:
		return ""
	if yerel_saat >= GUN_SONU_SAAT_A:
		return "a"
	if sessiz_sn >= GUN_SONU_SESSIZ_SN and yerel_saat >= GUN_SONU_SAAT_B:
		return "b"
	return ""

static func saat_metni(sn: float) -> String:
	var s := "%.1f" % (sn / 3600.0)
	return s if Dil.en_mi() else s.replace(".", ",")

## v8 B: arayüz süresi ("≈" önüne eklenir): 1 saatten kısa "36 dk", değilse "13,9 sa".
static func sure_metni(sn: float) -> String:
	if sn < 3600.0:
		return Dil.t("%d dk") % int(roundf(sn / 60.0))
	return Dil.t("%s sa") % saat_metni(sn)

## "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max"
## Gün sonu metninin öneki ("Günün özeti: "); kart/şerit/balon bunu kırpar.
static func gun_sonu_onek() -> String:
	return Dil.t("Günün özeti: ")

static func gun_sonu_metni(gun: Dictionary) -> String:
	var m := gun_sonu_onek() + Dil.t("sen ≈%s sa, ekip ≈%s sa · %d görev") % [saat_metni(float(gun.get("sen_sn", 0))), saat_metni(float(gun.get("ekip_sn", 0))), int(gun.get("gorev_toplam", 0))]
	var en := ""
	var en_sn := -1
	for c in gun.get("calisan_sira", []):
		if String(c.get("tur", "")) == "isci" and int(c.get("sn", 0)) > en_sn:
			en_sn = int(c["sn"])
			en = String(c.get("ad", ""))
	if en != "":
		m += " · " + Dil.t("en çalışkan: %s") % en
	return m

static func gun_sonu_olayi(gun: Dictionary, karar: String, zaman: float) -> Dictionary:
	return {"tur": "gun_sonu", "tarih": String(gun.get("tarih", "")), "kosul": karar, "sen_sn": int(gun.get("sen_sn", 0)), "ekip_sn": int(gun.get("ekip_sn", 0)),
		"gorev": int(gun.get("gorev_toplam", 0)), "metin": gun_sonu_metni(gun), "zaman": zaman, "simdi": zaman}

## En son etkinlik (unix): bütün müdürlerin last_active'inin en büyüğü.
static func son_etkinlik(veri: Dictionary) -> float:
	var en := 0.0
	for f in veri.get("floors", []):
		for m in f.get("managers", []):
			en = maxf(en, float(m.get("last_active", 0.0)))
			for w in m.get("workers", []):
				en = maxf(en, float(w.get("last_active", 0.0)))
	return en

## Uygulama bağlantısı: günde bir kez. Üretince günü Puantaj'da "bildirildi" işaretler. Ayar kapalıysa [] döner (işaretlemez).
static func gun_sonu_kontrol(puantaj: Puantaj, veri: Dictionary) -> Array:
	if puantaj == null or not puantaj.hazir_mi or not puantaj.gun_sonu_acik:
		return []
	var simdi := puantaj.simdi()
	var tarih := puantaj.tarih_of(simdi)
	var yerel_saat := fposmod(simdi + puantaj.tz_sn, 86400.0) / 3600.0
	var son := son_etkinlik(veri)
	var sessiz := (simdi - son) if son > 0.0 else 0.0
	var g := puantaj.gun(tarih)
	var karar := gun_sonu_karar(g, yerel_saat, sessiz, puantaj.bildirildi_mi(tarih))
	if karar == "":
		return []
	puantaj.bildirildi_isaretle(tarih)
	return [gun_sonu_olayi(g, karar, simdi)]
