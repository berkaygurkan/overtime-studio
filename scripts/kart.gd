class_name Kart
extends Control
## Bildirim kartı içeriği (320×72). Çizim: durum dili (Yazi.DURUM) renk + ikon, küçük portre, 3 satır metin.

const W := 320
const H := 72

const IPUCU_H := 16          ## v9.6.2: tıklanabilir kartın altına eklenen "↗ Claude'da aç" satırı # dil: yok (yorum)

var olay: Dictionary = {}
var tiklanabilir := false     ## müdürün local_id'si varsa (bildirim.gd belirler); true iken kart penceresi tıklama alır
var hover := false
var tikla_cb: Callable = Callable()

const ALT_PX := 12           ## 3. satır yazı boyu
const ALT_W := W - 70.0 - 14.0   ## 3. satır genişliği (_draw ile aynı)

## v10.6: "arkada sürüyor · 14 dk" (olayın suruyor_ts'i varsa; yoksa ""). Yalnız geçen süre.
static func suruyor_metni(e: Dictionary, simdi: float) -> String:
	var ts := float(e.get("suruyor_ts", 0.0))
	if ts <= 0.0:
		return ""
	return Dil.t("arkada %s") % Bekleme.suruyor_metni(simdi - ts)

## Tıklanabilir kartın alt satırı.
static func ipucu_metni() -> String:
	return Dil.t("↗ Claude'da aç")

const ORTA_PX := 14          ## 2. satır (soru) yazı boyu
const ORTA_W := W - 70.0 - 14.0   ## soru satırı genişliği (_draw ile aynı)

## v10.7: bekliyor kartında uzun soru en çok 2 satıra sarılır (kelime sınırı; sığmazsa son satır "…" ile biter). Diğer türler tek satır.
static func orta_satirlar(c: Dictionary, e: Dictionary) -> Array:
	var t := String(c.get("orta", ""))
	if String(e.get("tur", "")) == "bekliyor" and Yazi.olc(t, ORTA_PX) > ORTA_W:
		return Yazi.sar(t, ORTA_PX, ORTA_W, 2)
	return [t]

## 2. soru satırının eklediği yükseklik (olay verilmezse 0).
static func ek_yukseklik(e: Dictionary) -> int:
	if e.is_empty():
		return 0
	return int(ceilf(Yazi.yuk(ORTA_PX))) if orta_satirlar(icerik(e), e).size() > 1 else 0

## Kart yüksekliği: tıklanabilirse ipucu satırı, uzun soruda ikinci soru satırı kadar uzun.
static func yukseklik(tikla: bool, e: Dictionary = {}) -> int:
	return H + ek_yukseklik(e) + (IPUCU_H if tikla else 0)

## Hangi olay türleri açılabilir (yalnız müdür/işçi olayları; gun_sonu ve rekor değişmez).
static func tur_acilabilir(tur: String) -> bool:
	return tur in ["bekliyor", "bitti", "isci_bitti", "takildi", "izin"]

## Olaydan görüntü içeriği: {durum, sirket, ust, orta, alt, rol}
## 1. satır şirket (renkli) · 2. satır soru ya da özet · 3. satır "Geronimo bekliyor · 2 dk önce" / "Max işini bitirdi · 14 dk".
## v10.1: direktör müdür olayında (e["direktor"]) başlık "Ada · Şirket" olur ve adın önüne ★ çizilir (kart kenar rengi DEĞİŞMEZ). "yildiz" alanı çizimde vektör yıldız demektir.
static func icerik(e: Dictionary, simdi := -1.0) -> Dictionary:
	var c := _icerik_taban(e, simdi)
	if bool(e.get("direktor", false)) and String(c.get("rol", "")) == "mudur" and Kart.tur_acilabilir(String(e.get("tur", ""))):
		var ad := String(e.get("ad", ""))
		c["ust"] = "%s · %s" % [ad if ad != "" else Dil.t("Müdür"), String(c["ust"])]
		c["yildiz"] = true
	return c

static func _icerik_taban(e: Dictionary, simdi := -1.0) -> Dictionary:
	if simdi < 0.0 and e.has("simdi"):
		simdi = float(e["simdi"])
	if simdi < 0.0:
		simdi = Time.get_unix_time_from_system()
	var tur := String(e.get("tur", ""))
	var kat := String(e.get("kat", ""))
	var ad := String(e.get("ad", ""))
	var tip := String(e.get("tip", ""))
	var isci_ad := ad if ad != "" else Sprites.unvan(tip)
	var mudur_ad := ad if ad != "" else Dil.t("Müdür")
	var yas := ""
	if float(e.get("zaman", 0.0)) > 0.0:
		var sn := simdi - float(e["zaman"])
		yas = Dil.t("az önce") if sn < 60.0 else Dil.t("%s önce") % Detay.fmt_dur(sn)
	var yas_s := yas if yas != "" else Dil.t("az önce")
	var ozet := Yazi.duz(String(e.get("soru", "")))
	if ozet == "":
		ozet = Yazi.ilk_cumle(String(e.get("recap", "")))
	if ozet == "":
		ozet = Yazi.duz(String(e.get("guncel_is", "")))
	if ozet == "":
		ozet = Yazi.duz(String(e.get("baslik", "")))
	match tur:
		"bekliyor":
			var sec: Array = []
			for x in e.get("secenekler", []):
				sec.append(Detay.secenek_temiz(String(x)))
			# v10.6: arka planda iş sürüyorsa "az önce" yerine geçen süre ("Max bekliyor · arkada sürüyor · 14 dk"; tahmin yok)
			var sur := suruyor_metni(e, simdi)
			var son_k := sur if sur != "" else yas_s
			var alt_b := Dil.t("%s bekliyor · %s") % [mudur_ad, son_k]
			if not sec.is_empty():   # v9.3: seçenekler kısa hâliyle ("A / B · 2 dk önce") # dil: yok (yorum)
				var sec_m := " / ".join(PackedStringArray(sec.slice(0, 3)))
				alt_b = "%s · %s" % [sec_m, son_k]
				if sur != "" and Yazi.olc(alt_b, ALT_PX) > ALT_W:   # v10.6: süre kalır, seçenekler kısalır
					var kalan := ALT_W - Yazi.olc(" · " + sur, ALT_PX)
					alt_b = ("%s · %s" % [Yazi.kisalt(sec_m, ALT_PX, kalan), sur]) if kalan >= 48.0 else sur
			if sur != "" and Yazi.olc(alt_b, ALT_PX) > ALT_W:   # sığmazsa yalnız süre (bekleme zaten orta satırda yazıyor)
				alt_b = sur
			return {"durum": "waiting", "sirket": kat, "ust": kat, "orta": String(e.get("metin", Dil.t("Seni bekliyor: %s") % ozet)), "alt": alt_b, "rol": "mudur"}
		"izin":   # v10.4 E6: hook köprüsü (Claude Code izin istedi)
			var kat_i := kat if kat != "" else "Claude Code"
			return {"durum": "waiting", "sirket": kat_i, "ust": kat_i, "orta": String(e.get("metin", Dil.t("İzin istiyor"))), "alt": Dil.t("%s izin bekliyor · %s") % [mudur_ad, yas_s], "rol": "mudur"}
		"bitti":
			return {"durum": "idle", "sirket": kat, "ust": kat, "orta": String(e.get("metin", Dil.t("İş tamam: %s") % ozet)), "alt": Dil.t("%s · iş tamam · %s") % [mudur_ad, yas_s], "rol": "mudur"}
		"isci_bitti":
			var d := Yazi.duz(String(e.get("desc", "")))
			return {"durum": "done", "sirket": kat, "ust": kat, "orta": d if d != "" else ozet,
				"alt": Dil.t("%s işini bitirdi · %s") % [isci_ad, Detay.fmt_dur(float(e.get("sure", 0.0)))],
				"rol": Sprites.rol_of(tip)}
		"gun_sonu":   # v8: Mesai Defteri günlük özeti (metin: "Günün özeti: sen ≈1,8 sa, ekip ≈13,9 sa · 44 görev · en çalışkan: Max") # dil: yok (yorum)
			var parca: PackedStringArray = String(e.get("metin", "")).split(" · ")
			var ilk := String(parca[0]).trim_prefix(Olaylar.gun_sonu_onek()) if parca.size() > 0 else ""
			var kalan := " · ".join(parca.slice(1)) if parca.size() > 1 else ""
			return {"durum": "idle", "sirket": Dil.t("Mesai Defteri"), "ust": Dil.t("Mesai Defteri · günün özeti"), "orta": ilk, "alt": kalan if kalan != "" else Dil.t("Puantaj panosunda ayrıntı var"), "rol": "mudur"}
		"rekor":
			return {"durum": "working", "sirket": "Overtime", "ust": Dil.t("Yeni rekor"), "orta": String(e.get("metin", Dil.t("Yeni rekor!"))), "alt": Dil.t("Bugünün en kalabalık mesaisi"), "rol": "mudur"}
		"takildi":
			var d2 := Yazi.duz(String(e.get("desc", "")))
			return {"durum": "stale", "sirket": kat, "ust": kat, "orta": d2 if d2 != "" else ozet,
				"alt": Dil.t("%s takıldı · %s yanıt yok") % [isci_ad, Detay.fmt_dur(float(e.get("sure", 0.0)))],
				"rol": Sprites.rol_of(tip)}
	return {"durum": "idle", "sirket": kat, "ust": kat, "orta": "", "alt": "", "rol": "mudur"}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)

func olay_ver(e: Dictionary) -> void:
	olay = e
	var h0 := yukseklik(tiklanabilir, e)
	custom_minimum_size = Vector2(W, h0)
	size = Vector2(W, h0)
	queue_redraw()

func tikla_ayarla(acik: bool, cb: Callable) -> void:
	tiklanabilir = acik
	tikla_cb = cb
	var h := yukseklik(acik, olay)
	custom_minimum_size = Vector2(W, h)
	size = Vector2(W, h)
	mouse_filter = Control.MOUSE_FILTER_STOP if acik else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if acik else Control.CURSOR_ARROW
	if acik and not mouse_entered.is_connected(_giris):
		mouse_entered.connect(_giris)
		mouse_exited.connect(_cikis)
	queue_redraw()

func _giris() -> void:
	hover = true
	queue_redraw()

func _cikis() -> void:
	hover = false
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if tiklanabilir and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		tikla()

## YALNIZ kullanıcı tıklamasıyla (ya da test) çağrılır.
func tikla() -> void:
	if tiklanabilir and tikla_cb.is_valid():
		tikla_cb.call()

func _draw() -> void:
	var c := icerik(olay)
	var dd: Dictionary = Yazi.durum(String(c["durum"]))
	var renk: Color = dd["renk"]
	var tur_k := String(olay.get("tur", ""))
	if tur_k in OlayGorsel.TURLER:   # v8b renk dili: kart kenarı + köşe simgesi olay renginde
		renk = OlayGorsel.renk(tur_k)
	var zemin := Yazi.KOYU
	var ek := float(ek_yukseklik(olay))
	var kh := float(yukseklik(tiklanabilir, olay))
	Yazi.kutu(self, Rect2(2, 2, W - 4, kh - 4), Color(zemin.r, zemin.g, zemin.b, 0.97), 14.0, renk, 2.0)
	# portre kutusu
	var pr := Rect2(9, 7, 50, 58.0 + ek)
	var sk := Yazi.sirket_renk(String(c["sirket"]))
	Yazi.kutu(self, pr, Color(sk.r, sk.g, sk.b, 0.38), 10.0, Color(sk.r, sk.g, sk.b, 0.9), 1.5)
	var anim := "yaz" if String(c["durum"]) == "working" else "bos"
	var tex := Sprites.karakter(String(c["rol"]), anim, 0)
	var ts := tex.get_size() * 3.0
	draw_texture_rect(tex, Rect2(pr.get_center() - ts * 0.5, ts), false)
	# durum rozeti (portrenin sağ üst köşesi; kartın sağ üstü ⌂ düğmesine (kart_dugme.gd) ayrıldı)
	var rc := Vector2(pr.end.x - 3.0, pr.position.y + 9.0)
	draw_circle(rc, 10.5, zemin)
	draw_circle(rc, 9.0, renk)
	Yazi.ikon(self, String(dd["ikon"]), rc, 4.2, Yazi.yazi_rengi(renk), renk)
	var x := 70.0
	var mw := W - x - 36.0
	var yil_w := 0.0
	if bool(c.get("yildiz", false)):   # v10.1: direktör: adın önünde altın ★ (vektör)
		Yazi.ikon(self, "yildiz", Vector2(x + 5.5, 8.0 + Yazi.yuk(13) * 0.5), 5.5, Color("f2c14e"), zemin)
		yil_w = 15.0
	Yazi.yaz(self, String(c["ust"]), Vector2(x + yil_w, 8), 13, Yazi.sirket_yazi(String(c["sirket"])), zemin, mw - yil_w)
	var orta_s := orta_satirlar(c, olay)
	for oi in orta_s.size():
		Yazi.yaz(self, String(orta_s[oi]), Vector2(x, 27.0 + oi * ek), ORTA_PX, Color.WHITE, zemin, W - x - 14.0)
	var alt_renk := renk if String(c["durum"]) in ["waiting", "stale"] else Color("c5cde0")
	Yazi.yaz(self, String(c["alt"]), Vector2(x, 47.0 + ek), 12, alt_renk, zemin, W - x - 14.0)
	if tiklanabilir:   # ipucu kendi satırında (⌂ düğmesi sağ üstte, çakışmaz)
		var ic := Color("ffffff") if hover else Color("9fb4ff")
		Yazi.yaz(self, ipucu_metni(), Vector2(x, float(H) + ek - 4.0), 11, ic, zemin, W - x - 14.0)
	var logo := Marka.simge(16)
	if logo != null:
		draw_texture(logo, Vector2(W - 24.0, 7.0))
