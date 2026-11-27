class_name PuantajPano
extends Control
## v8 B1 — Puantaj panosu (Mesai Defteri): detay gibi opak kâğıt kart + Kaydirici. Arkada plaza görünür kalır.
## Sekmeler (Bugün · Bu hafta · Bu ay · Token) kartın üstünde sabit; altı kaydırılır. Veri: app.puantaj (Puantaj). Bütün süreler "≈" ile yazılır.
## goster() · yenile() · sekme_ayarla(i) · hedef_at(p) · kaydir(dir) · csv_kaydet() ; statik: ad_tipi(ad, tur), gun_adi(tarih), sure(sn), kisa_yol(yol)

const W := 420
const H := 660
const KART := Rect2(12, 58, 396, 590)
const KENAR := 14.0
const SEKME_R := [Rect2(24, 66, 89, 28), Rect2(117, 66, 89, 28), Rect2(210, 66, 89, 28), Rect2(303, 66, 83, 28)]   # v10.3: 4. sekme Token
const IC_Y := 102.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")
const SEN_RENK := Color("e0a21a")
const EKIP_RENK := Color("3b78c9")
const CALISAN_SATIR := 36.0
const MAX_CALISAN := 8
const MAX_SIRKET := 6

var app: Node = null
var sekme := 0
var kay := Kaydirici.new()
var hover := ""
var csv_mesaj := ""                  ## "Kaydedildi: Belgeler/Overtime/puantaj_2026-11-25.csv"
var csv_yol := ""                    ## son yazılan dosya (tam yol)
var _ic: Control
var _d: Dictionary = {}              ## {oz, son7, ayin, bugun}
var _hedefler: Array = []            ## {r (uygulama koordinatı), tip, ...}
var _bekle_tm: Timer
var _tok: Dictionary = {}            ## v10.3 Token sekmesi önbelleği (yenile içinde hesaplanır; çizimde Puantaj/Zincir çağrısı yok)

func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	_ic = Control.new()
	_ic.position = Vector2(KART.position.x, IC_Y)
	_ic.size = Vector2(KART.size.x, KART.end.y - IC_Y - 8.0)
	_ic.clip_contents = true
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ic.draw.connect(_ic_ciz)
	add_child(_ic)
	kay.degisti = func(): _ic.queue_redraw()
	# ilk tarama sürerken "hesaplanıyor %NN" (yalnız görünürken, 2 fps)
	_bekle_tm = Timer.new()
	_bekle_tm.wait_time = 0.5
	_bekle_tm.timeout.connect(_bekle_tik)
	add_child(_bekle_tm)

func _bekle_tik() -> void:
	if not visible or app == null or app.puantaj == null:
		_bekle_tm.stop()
		return
	if app.puantaj.hazir_mi:
		_bekle_tm.stop()
		yenile()
	else:
		_ic.queue_redraw()

func _pz() -> Puantaj:
	return app.puantaj if app != null else null

func hazir() -> bool:
	var p := _pz()
	return p != null and p.hazir_mi

## Panoyu açarken: sekmeyi koru, kaydırmayı sıfırla, veriyi hesapla.
func goster() -> void:
	kay.ofs = 0.0
	csv_mesaj = ""
	yenile()
	if _pz() != null and not _pz().hazir_mi:
		_bekle_tm.start()

func yenile() -> void:
	_d = {}
	var p := _pz()
	if p != null and p.hazir_mi:
		var oz: Dictionary
		match sekme:
			1: oz = p.hafta()
			2: oz = p.ay()
			_: oz = p.bugun()
		_d = {"oz": oz, "son7": p.son7(), "ayin": p.ayin_calisani(), "bugun": oz if sekme == 0 else p.bugun()}
		if sekme == 3:
			_tok = _token_hesapla(p)
	queue_redraw()
	if _ic:
		_ic.queue_redraw()

func sekme_ayarla(i: int) -> void:
	sekme = clampi(i, 0, 3)
	kay.ofs = 0.0
	yenile()

func kaydir(dir: int) -> void:
	kay.tekerlek(dir)
	_ic.queue_redraw()

func hedef_at(p: Vector2) -> Dictionary:
	for i in 4:
		if (SEKME_R[i] as Rect2).has_point(p):
			return {"tip": "sekme", "idx": i, "kimlik": "sekme:%d" % i, "nokta": (SEKME_R[i] as Rect2).position}
	if _ic != null and Rect2(_ic.position, _ic.size).has_point(p):
		for h in _hedefler:
			if (h["r"] as Rect2).has_point(p):
				return h
	if KART.has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

# ---------------------------------------------------------------- CSV
## CSV'yi yazar: test modunda geçici klasör, normal modda Belgeler/Overtime/puantaj_YYYY-MM-DD.csv. Dialog açmaz.
func csv_kaydet() -> bool:
	var p := _pz()
	if p == null:
		csv_mesaj = Dil.t("Puantaj kapalı: kaydedilecek veri yok.")
		_ic.queue_redraw()
		return false
	var yol: String = app.csv_yolu(p.bugun_anahtar())
	var ok := p.csv_kaydet(yol)
	csv_yol = yol if ok else ""
	csv_mesaj = Dil.t("Kaydedildi: %s") % kisa_yol(yol) if ok else Dil.t("Kaydedilemedi: %s") % kisa_yol(yol)
	_ic.queue_redraw()
	return ok

## Plakada gösterilecek kısa yol: "Belgeler/Overtime/puantaj_2026-11-25.csv" (dizinin son iki adı).
static func kisa_yol(yol: String) -> String:
	var y := yol.replace("\\", "/")
	var dosya := y.get_file()
	var dizin := y.get_base_dir()
	var son := dizin.get_file()
	var ust := dizin.get_base_dir().get_file()
	if son == "Overtime":
		return "Belgeler/Overtime/" + dosya
	return "%s/%s/%s" % [ust, son, dosya] if ust != "" else "%s/%s" % [son, dosya]

# ---------------------------------------------------------------- yardımcılar
## "≈13,9 sa" / "≈36 dk"
static func sure(sn: float) -> String:
	return "≈" + Olaylar.sure_metni(sn)

static func gun_adi(tarih: String) -> String:
	var t := int(Time.get_unix_time_from_datetime_string(tarih + "T12:00:00"))
	return gun_kisa(int(Time.get_datetime_dict_from_unix_time(t)["weekday"]))

## Gün kısaltması (0 = pazar). Türkçe standart kısaltmalar (Paz/Pzt karışıyordu).
static func gun_kisa(i: int) -> String:
	match i:
		0: return Dil.t("Paz")
		1: return Dil.t("Pts")
		2: return Dil.t("Sal")
		3: return Dil.t("Çar")
		4: return Dil.t("Per")
		5: return Dil.t("Cum")
		_: return Dil.t("Cts")

## Sekme adı: 0 bugün · 1 bu hafta · 2 bu ay.
static func sekme_adi(i: int) -> String:
	match i:
		0: return Dil.t("Bugün")
		1: return Dil.t("Bu hafta")
		2: return Dil.t("Bu ay")
		_: return Dil.t("Token")

## "5 görev" / "1 görev" (İngilizcede tekil/çoğul).
static func gorev_say(n: int) -> String:
	return Dil.t("1 görev") if n == 1 else Dil.t("%d görev") % n

## Çalışan adından tip anahtarı: işçi için Isimler tipi ("uygulayici"…, bilinmiyorsa "serbest"), müdür için "mudur".
static func ad_tipi(ad: String, tur: String) -> String:
	if tur == "mudur":
		return "mudur"
	for tp in Isimler.ISCI_TIPLERI:
		if Isimler.isci_ad(tp) == ad:
			return tp
	return "serbest"

static func unvan_of(ad: String, tur: String) -> String:
	if tur == "mudur":
		return Dil.t("Müdür")
	return Sprites.unvan(ad_tipi(ad, tur))

static func baslik(c: CanvasItem, t: String, x: float, y: float, bw: float) -> float:
	Yazi.yaz(c, t, Vector2(x, y), 12, SOLUK, KAGIT)
	c.draw_rect(Rect2(x, y + Yazi.yuk(12) + 1.0, bw, 1.5), Color("c9bfa6"))
	return y + Yazi.yuk(12) + 7.0

## Büyük sayı + etiket kutusu; genişlik w. Dönen: sağ-alt y.
static func stat(c: CanvasItem, r: Rect2, sayi: String, etiket: String) -> void:
	Yazi.kutu(c, r, KAGIT2, 8.0, Color("c9bfa6"), 1.5)
	Yazi.yaz(c, sayi, Vector2(r.position.x + 8, r.position.y + 5), 17, YAZI, KAGIT2, r.size.x - 12.0)
	Yazi.yaz(c, etiket, Vector2(r.position.x + 8, r.position.y + 5 + Yazi.yuk(17)), 11, SOLUK, KAGIT2, r.size.x - 12.0)

## Çerçeveli portre (sprite yüzü). r: çerçeve; altın kenar.
static func portre(c: CanvasItem, r: Rect2, tip: String, tur: String, altin := true) -> void:
	Yazi.kutu(c, r, Color("2a3358"), 10.0, Color("e0a21a") if altin else Color("9fb0d8"), 3.0)
	Yazi.kutu(c, r.grow(-5.0), Color("3a4670"), 7.0)
	var rol := "mudur" if tur == "mudur" else Sprites.rol_of(tip)
	var tex: Texture2D = Sprites.karakter(rol, "bos", 0)
	var ts := tex.get_size() * 3.0
	c.draw_texture_rect(tex, Rect2(r.get_center() - ts * 0.5, ts), false)

# ---------------------------------------------------------------- çizim
func _draw() -> void:
	# başlık plakası (geri düğmesinin sağı)
	Yazi.plaka(self, Dil.t("Mesai Defteri"), Vector2(96, 10), 15, Color("ffd24a"), Yazi.KOYU, Vector2(10, 3), 8.0, 0.0, Color(1, 1, 1, 0.5))
	var p := _pz()
	var alt := Dil.t("Puantaj kapalı")
	if p != null:
		alt = Dil.t("Puantaj hesaplanıyor… %%%d") % int(roundf(p.ilerleme * 100.0)) if not p.hazir_mi else Dil.t("Süreler ≈ ile yazılır · eşik ≈%d dk") % int(roundf(p.esik_sn / 60.0))
	Yazi.plaka(self, alt, Vector2(96, 34), 12, Color("c9d2ea"), Yazi.KOYU, Vector2(8, 1), 6.0, 280.0)
	# kart + sekmeler
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	for i in 4:
		var r: Rect2 = SEKME_R[i]
		var aktif := i == sekme
		var hv := hover == "sekme:%d" % i
		var bg := Color("e8c46a") if aktif else (Color("e4d9bd") if hv else KAGIT2)
		Yazi.kutu(self, r, bg, 8.0, YAZI if aktif else Color("b6a98a"), 2.0 if aktif else 1.5)
		Yazi.yaz_orta(self, sekme_adi(i), r.get_center(), 14, YAZI, bg)

func _ic_ciz() -> void:
	var c := _ic
	_hedefler.clear()
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 6.0 - kay.ofs
	var p := _pz()
	if p == null:
		Yazi.yaz(c, Dil.t("Puantaj şu an kapalı."), Vector2(x, y), 15, YAZI, KAGIT)
		return
	if not p.hazir_mi:
		var pr := clampf(p.ilerleme, 0.0, 1.0)
		Yazi.yaz(c, Dil.t("Puantaj hesaplanıyor… %%%d") % int(roundf(pr * 100.0)), Vector2(x, y + 20), 17, YAZI, KAGIT, bw)
		Yazi.kutu(c, Rect2(x, y + 54, bw, 12), Color("d9cfb4"), 6.0)
		if pr > 0.0:
			Yazi.kutu(c, Rect2(x, y + 54, maxf(12.0, bw * pr), 12), EKIP_RENK, 6.0)
		Yazi.yaz(c, Dil.t("İlk tarama bir kez yapılır; sonra yalnız yeni satırlar okunur."), Vector2(x, y + 76), 12, SOLUK, KAGIT, bw)
		return
	if _d.is_empty():
		yenile()
		return
	var oz: Dictionary = _d["oz"]
	if sekme == 3:
		y = _token_ciz(c, x, y, bw)
	else:
		y = _ozet_ciz(c, x, y, bw, oz)
	_alt_ciz(c, x, y, bw)

## Bugün / Bu hafta / Bu ay sekmelerinin gövdesi; dönen: sonraki y.
func _ozet_ciz(c: CanvasItem, x: float, y: float, bw: float, oz: Dictionary) -> float:
	var ekip := float(oz.get("ekip_sn", 0))
	var sen := float(oz.get("sen_sn", 0))
	var ekip_baslik := ""
	match sekme:
		0: ekip_baslik = Dil.t("Ekip bugün %s mesai yaptı") % sure(ekip)
		1: ekip_baslik = Dil.t("Ekip bu hafta %s mesai yaptı") % sure(ekip)
		_: ekip_baslik = Dil.t("Ekip bu ay %s mesai yaptı") % sure(ekip)
	# --- büyük satır
	for l in Yazi.sar(ekip_baslik, 18, bw, 2):
		Yazi.yaz(c, String(l), Vector2(x, y), 18, YAZI, KAGIT)
		y += Yazi.yuk(18) + 1.0
	y += 1.0
	Yazi.yaz(c, Dil.t("Paralel çalışan işçilerin toplamı; 24 saati aşabilir"), Vector2(x, y), 11, SOLUK, KAGIT, bw)   # v9.5: ekip süresi paralel işçilerin toplamıdır
	y += Yazi.yuk(11) + 4.0
	Yazi.yaz(c, Dil.t("Sen %s · overtime %s") % [sure(sen), sure(float(oz.get("overtime_sn", 0)))], Vector2(x, y), 13, YAZI, KAGIT, bw)
	y += Yazi.yuk(13) + 2.0
	Yazi.yaz(c, Dil.t("Sen yokken %s · gece %s") % [sure(float(oz.get("yokken_sn", 0))), sure(float(oz.get("gece_sn", 0)))], Vector2(x, y), 13, SOLUK, KAGIT, bw)
	y += Yazi.yuk(13) + 10.0
	# --- görevler
	y = baslik(c, Dil.t("GÖREVLER"), x, y, bw)
	var g: Dictionary = oz.get("gorev", {})
	var tw := (bw - 12.0) / 3.0
	var gl := [[str(int(g.get("isci", 0))), Dil.t("işçi görevi")], [str(int(g.get("adim", 0))), Dil.t("plan adımı")], [str(int(g.get("tur", 0))), Dil.t("kapanan tur")]]
	for i in 3:
		stat(c, Rect2(x + i * (tw + 6.0), y, tw, 46), String(gl[i][0]), String(gl[i][1]))
	y += 46.0 + 12.0
	# --- 7 günlük çubuk grafik
	y = baslik(c, Dil.t("SON 7 GÜN · sen ve ekip"), x, y, bw)
	y = _cubuk_grafik(c, x, y, bw)
	# --- şirketler
	var ss: Array = oz.get("sirket_sira", [])
	y = baslik(c, Dil.t("ŞİRKETLER"), x, y, bw)
	if ss.is_empty():
		Yazi.yaz(c, Dil.t("Bu aralıkta kayıt yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	var en_ss := 1.0
	for s in ss:
		en_ss = maxf(en_ss, float(s["ekip_sn"]))
	for i in mini(ss.size(), MAX_SIRKET):
		var s: Dictionary = ss[i]
		var rk := Yazi.sirket_renk(String(s["sirket"]))
		var sag := "%s · %s" % [sure(float(s["ekip_sn"])), gorev_say(int(s["gorev"]))]
		var sw := Yazi.olc(sag, 12)
		Yazi.yaz(c, Dil.t(Okuyucu.GIZLI_AD) if String(s["sirket"]) == Okuyucu.GIZLI_AD else String(s["sirket"]), Vector2(x, y), 13, YAZI, KAGIT, bw - sw - 10.0)
		Yazi.yaz(c, sag, Vector2(x + bw - sw, y + 1), 12, SOLUK, KAGIT)
		y += Yazi.yuk(13) + 2.0
		Yazi.kutu(c, Rect2(x, y, bw, 8), Color("d9cfb4"), 4.0)
		Yazi.kutu(c, Rect2(x, y, maxf(8.0, bw * float(s["ekip_sn"]) / en_ss), 8), rk, 4.0)
		y += 8.0 + 8.0
	y += 4.0
	# --- çalışan sıralaması
	var cs: Array = oz.get("calisan_sira", [])
	y = baslik(c, Dil.t("ÇALIŞANLAR · ad · rol · süre · görev"), x, y, bw)
	if cs.is_empty():
		Yazi.yaz(c, Dil.t("Bu aralıkta kayıt yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	for i in mini(cs.size(), MAX_CALISAN):
		y = _calisan_satiri(c, i, cs[i], x, y, bw)
	y += 6.0
	# --- Ayın çalışanı
	y = baslik(c, Dil.t("AYIN ÇALIŞANI"), x, y, bw)
	y = _ayin_calisani(c, x, y, bw)
	# --- yoğunluk
	y = baslik(c, Dil.t("BUGÜNKÜ YOĞUNLUK"), x, y, bw)
	y = _sparkline(c, x, y, bw)
	return y

## CSV düğmesi + mesajı + kaydırıcı (bütün sekmelerde ortak).
func _alt_ciz(c: CanvasItem, x: float, y: float, bw: float) -> void:
	# --- CSV
	var br := Rect2(x, y, bw, 34)
	var hv := hover == "csv"
	var bg := Color("34406a") if hv else Yazi.KOYU
	Yazi.kutu(c, br, bg, 9.0, Color("ffd24a"), 1.5)
	Yazi.ikon(c, "cubuk", br.position + Vector2(22, 17), 6.0, Color("ffd24a"))
	Yazi.yaz(c, Dil.t("CSV olarak kaydet"), Vector2(br.position.x + 42, br.position.y + (34.0 - Yazi.yuk(14)) * 0.5), 14, Color.WHITE, bg, bw - 50.0)
	_hedef_ekle(br, {"tip": "csv", "kimlik": "csv"})
	y += 34.0 + 8.0
	if csv_mesaj != "":
		var satirlar: Array = Yazi.sar(csv_mesaj, 12, bw - 20.0, 3)
		var ph := 12.0 + satirlar.size() * Yazi.yuk(12)
		Yazi.kutu(c, Rect2(x, y, bw, ph), Yazi.KOYU, 8.0, Color(1, 1, 1, 0.35), 1.0)
		var yy := y + 6.0
		for l in satirlar:
			Yazi.yaz(c, String(l), Vector2(x + 10, yy), 12, Color("8ee6b0") if csv_yol != "" else Color("ffb067"), Yazi.KOYU, bw - 20.0)
			yy += Yazi.yuk(12)
		y += ph + 8.0
	y += 6.0
	var toplam := y + kay.ofs
	var gorunur := _ic.size.y
	var org := _ic.position
	kay.adim = 40.0
	kay.duzen(Rect2(org, _ic.size), Rect2(org.x + _ic.size.x - Kaydirici.BAR_W - 2.0, org.y + 2.0, Kaydirici.BAR_W, gorunur - 4.0), toplam, gorunur)
	kay.ciz(c, org, Color(0.16, 0.14, 0.2, 0.12), Color(0.16, 0.14, 0.2, 0.5), Color(0.16, 0.14, 0.2, 0.8))

func _hedef_ekle(r: Rect2, h: Dictionary) -> void:
	h["r"] = Rect2(r.position + _ic.position, r.size)
	h["nokta"] = (h["r"] as Rect2).position
	_hedefler.append(h)

func _cubuk_grafik(c: CanvasItem, x: float, y: float, bw: float) -> float:
	var son7: Array = _d.get("son7", [])
	var en := 3600.0
	for g in son7:
		en = maxf(en, maxf(float(g["ekip_sn"]), float(g["sen_sn"])))
	var gh := 92.0
	var alt := y + gh
	# lejant
	var lx := x
	for lg in [[SEN_RENK, Dil.t("Sen")], [EKIP_RENK, Dil.t("Ekip")]]:
		Yazi.kutu(c, Rect2(lx, y + 2, 12, 12), lg[0], 3.0)
		lx += 16.0 + Yazi.yaz(c, String(lg[1]), Vector2(lx + 16.0, y), 12, YAZI, KAGIT) + 12.0
	var ust := Dil.t("en çok %s") % sure(en)
	Yazi.yaz(c, ust, Vector2(x + bw - Yazi.olc(ust, 11), y + 1), 11, SOLUK, KAGIT)
	y += 20.0 + 14.0   # +14: en yüksek ekip çubuğunun değer etiketi için pay
	alt = y + gh
	c.draw_rect(Rect2(x, alt, bw, 1.5), Color("9a8e72"))
	var n := maxi(son7.size(), 1)
	var kw := bw / float(n)
	var en_i := -1   # v9.5: ekip ekseni değer etiketi: en yüksek ekip çubuğunun üstünde sayı
	var en_ekip := 0.0
	for i in son7.size():
		if float(son7[i]["ekip_sn"]) > en_ekip:
			en_ekip = float(son7[i]["ekip_sn"])
			en_i = i
	if en_i >= 0:
		var et := sure(en_ekip)
		var ew := Yazi.olc(et, 11)
		var ex := clampf(x + en_i * kw + kw * 0.5 - ew * 0.5, x, x + bw - ew)
		Yazi.yaz(c, et, Vector2(ex, alt - gh * en_ekip / en - Yazi.yuk(11) - 2.0), 11, EKIP_RENK.darkened(0.2), KAGIT)
	for i in son7.size():
		var g: Dictionary = son7[i]
		var gx := x + i * kw
		var bwid := (kw - 10.0) * 0.5
		var h_sen := gh * float(g["sen_sn"]) / en
		var h_ekip := gh * float(g["ekip_sn"]) / en
		if h_sen > 0.5:
			Yazi.kutu(c, Rect2(gx + 4.0, alt - maxf(h_sen, 2.0), bwid, maxf(h_sen, 2.0)), SEN_RENK, 2.0)
		if h_ekip > 0.5:
			Yazi.kutu(c, Rect2(gx + 4.0 + bwid + 2.0, alt - maxf(h_ekip, 2.0), bwid, maxf(h_ekip, 2.0)), EKIP_RENK, 2.0)
		var bugun_mu := i == son7.size() - 1
		var ad := gun_adi(String(g["tarih"]))
		var aw := Yazi.olc(ad, 11)
		if bugun_mu:
			Yazi.kutu(c, Rect2(gx + kw * 0.5 - aw * 0.5 - 4.0, alt + 3.0, aw + 8.0, Yazi.yuk(11) + 2.0), Color("e8c46a"), 5.0)
			Yazi.yaz(c, ad, Vector2(gx + kw * 0.5 - aw * 0.5, alt + 4.0), 11, YAZI, Color("e8c46a"))
		else:
			Yazi.yaz(c, ad, Vector2(gx + kw * 0.5 - aw * 0.5, alt + 4.0), 11, SOLUK, KAGIT)
	return alt + Yazi.yuk(11) + 16.0

func _calisan_satiri(c: CanvasItem, i: int, k: Dictionary, x: float, y: float, bw: float) -> float:
	var ad := String(k["ad"])
	var tur := String(k["tur"])
	var tip := ad_tipi(ad, tur)
	var r := Rect2(x, y, bw, CALISAN_SATIR)
	var kim := "c:" + ad
	var hv := hover == kim
	Yazi.kutu(c, r, Color("e4d9bd") if hv else KAGIT2, 8.0, Color("c9bfa6"), 1.0)
	Yazi.yaz(c, str(i + 1), Vector2(x + 8, y + (CALISAN_SATIR - Yazi.yuk(13)) * 0.5), 13, SOLUK, Color("e4d9bd") if hv else KAGIT2)
	var rol := "mudur" if tur == "mudur" else Sprites.rol_of(tip)
	var tex: Texture2D = Sprites.karakter(rol, "bos", 0)
	var ts := tex.get_size()
	c.draw_texture_rect(tex, Rect2(Vector2(x + 28, y + CALISAN_SATIR * 0.5 - ts.y * 0.5), ts), false)
	var bg := Color("e4d9bd") if hv else KAGIT2
	var sag := "%s · %s" % [sure(float(k["sn"])), gorev_say(int(k["gorev"]))]
	var sw := Yazi.olc(sag, 12)
	var nx := x + 28 + ts.x + 8.0
	var nw := Yazi.yaz(c, ad, Vector2(nx, y + 3), 13, YAZI, bg, bw - (nx - x) - sw - 14.0)
	var rl := unvan_of(ad, tur)
	Yazi.yaz(c, rl, Vector2(nx, y + 3 + Yazi.yuk(13)), 11, SOLUK, bg, bw - (nx - x) - sw - 14.0)
	Yazi.yaz(c, sag, Vector2(x + bw - sw - 8, y + (CALISAN_SATIR - Yazi.yuk(12)) * 0.5), 12, YAZI, bg)
	_hedef_ekle(r, {"tip": "calisan", "ad": ad, "tur": tur, "kimlik": kim})
	return y + CALISAN_SATIR + 4.0

func _ayin_calisani(c: CanvasItem, x: float, y: float, bw: float) -> float:
	var a: Dictionary = _d.get("ayin", {})
	var h := 92.0
	var r := Rect2(x, y, bw, h)
	if a.is_empty():
		Yazi.kutu(c, r, KAGIT2, 8.0, Color("c9bfa6"), 1.0)
		Yazi.yaz(c, Dil.t("Bu ay henüz işçi görevi bitmedi."), Vector2(x + 12, y + (h - Yazi.yuk(13)) * 0.5), 13, SOLUK, KAGIT2, bw - 24.0)
		return y + h + 10.0
	var ad := String(a["ad"])
	var tip := ad_tipi(ad, "isci")
	var kim := "c:" + ad
	var hv := hover == kim
	var bg := Color("e4d9bd") if hv else KAGIT2
	Yazi.kutu(c, r, bg, 8.0, Color("e0a21a"), 2.0)
	portre(c, Rect2(x + 8, y + 6, 80, h - 12), tip, "isci")
	var tx := x + 100.0
	Yazi.ikon(c, "yildiz", Vector2(tx + 6, y + 15), 6.0, Color("c77d00"))
	Yazi.yaz(c, Dil.t("AYIN ÇALIŞANI"), Vector2(tx + 18, y + 8), 12, SOLUK, bg)
	Yazi.yaz(c, ad, Vector2(tx, y + 26), 20, YAZI, bg, bw - 112.0)
	Yazi.yaz(c, Sprites.unvan(tip), Vector2(tx, y + 26 + Yazi.yuk(20)), 12, SOLUK, bg, bw - 112.0)
	Yazi.yaz(c, "%s · %s" % [sure(float(a["sn"])), gorev_say(int(a["gorev"]))], Vector2(tx, y + 26 + Yazi.yuk(20) + Yazi.yuk(12)), 12, YAZI, bg, bw - 112.0)
	_hedef_ekle(r, {"tip": "calisan", "ad": ad, "tur": "isci", "kimlik": kim})
	return y + h + 10.0

func _sparkline(c: CanvasItem, x: float, y: float, bw: float) -> float:
	var bu: Dictionary = _d.get("bugun", {})
	var egri: Array = bu.get("yogunluk_egri", [])
	var gh := 56.0
	var r := Rect2(x, y, bw, gh)
	Yazi.kutu(c, r, KAGIT2, 6.0, Color("c9bfa6"), 1.0)
	var en := 1.0
	for v in egri:
		en = maxf(en, float(v))
	if egri.size() >= 2:
		var pts := PackedVector2Array()
		pts.append(Vector2(r.position.x + 4.0, r.end.y - 4.0))
		for i in egri.size():
			var px := r.position.x + 4.0 + (bw - 8.0) * float(i) / float(egri.size() - 1)
			var py := r.end.y - 4.0 - (gh - 12.0) * float(egri[i]) / en
			pts.append(Vector2(px, py))
		pts.append(Vector2(r.end.x - 4.0, r.end.y - 4.0))
		c.draw_colored_polygon(pts, Color(EKIP_RENK.r, EKIP_RENK.g, EKIP_RENK.b, 0.28))
		c.draw_polyline(pts.slice(1, pts.size() - 1), EKIP_RENK, 2.0, true)
	var ly := y + gh + 2.0
	for sa in [0, 6, 12, 18, 24]:
		var tx := "%02d" % sa
		var lx := clampf(x + bw * float(sa) / 24.0 - Yazi.olc(tx, 11) * 0.5, x, x + bw - Yazi.olc(tx, 11))
		Yazi.yaz(c, tx, Vector2(lx, ly), 11, SOLUK, KAGIT)
	ly += Yazi.yuk(11) + 4.0
	var eys := String(bu.get("en_yogun_saat", ""))
	Yazi.yaz(c, Dil.t("en yoğun saat: %s") % (eys if eys != "" else "—"), Vector2(x, ly), 13, YAZI, KAGIT, bw)
	ly += Yazi.yuk(13) + 1.0
	Yazi.yaz(c, Dil.t("bugünkü rekor: %d iş aynı anda") % int(bu.get("rekor_eszaman", 0)), Vector2(x, ly), 12, SOLUK, KAGIT, bw)
	return ly + Yazi.yuk(12) + 12.0

# ---------------------------------------------------------------- v10.3 Token sekmesi
## "≈18" değil "%18" (TR) / "18%" (EN). pay 0–1.
static func yuzde(pay: float) -> String:
	var n := int(roundf(clampf(pay, 0.0, 1.0) * 100.0))
	return "%d%%" % n if Dil.en_mi() else "%%%d" % n

## Şerit anahtarının görünen adı ("direktor" / "diger" / kullanıcının şerit etiketi).
static func serit_adi(k: String) -> String:
	if k == Zincir.SERIT_DIREKTOR:
		return Dil.t("Direktör")
	if k == Zincir.SERIT_DIGER:
		return Dil.t("Diğer")
	return k

## Müdürün görünen adı (okuyucu `ad`), yoksa kısa id.
static func mudur_adi(veri: Dictionary, mid: String) -> String:
	for f in veri.get("floors", []):
		for m in f.get("managers", []):
			if String(m.get("id", "")) == mid and String(m.get("ad", "")) != "":
				return String(m["ad"])
	return mid.substr(0, 8)

## Veri turunda (yenile) hesaplanır: {bu, ha, ad:{mid:ad}, serit:{anahtar:{token,pay}}, dir_token, dir_pay}.
func _token_hesapla(p: Puantaj) -> Dictionary:
	var bu := p.token_bugun()
	var ha := p.token_hafta()
	var veri: Dictionary = app.get("_veri") if app != null else {}
	var ad_of := {}
	var dir_kat := {}
	for f in veri.get("floors", []):
		var dir_var := false
		for m in f.get("managers", []):
			ad_of[String(m.get("id", ""))] = mudur_adi(veri, String(m.get("id", "")))
			if bool(m.get("direktor", false)) or String(m.get("rutbe", "")) == "direktor":
				dir_var = true
		if dir_var and dir_kat.is_empty():
			dir_kat = f
	var serit := {}
	if not dir_kat.is_empty():
		serit = Zincir.token_serit(dir_kat, bu["oturum"])
	var dt: Dictionary = serit.get(Zincir.SERIT_DIREKTOR, {"token": 0, "pay": 0.0})
	return {"bu": bu, "ha": ha, "ad": ad_of, "serit": serit, "dir_token": int(dt["token"]), "dir_pay": float(dt["pay"]),
		"sirali_oturum": _oturum_sirala(bu["oturum"])}

## En çok token harcayan oturumlar: [[mid, token]] azalan, en çok 5.
static func _oturum_sirala(oturum: Dictionary) -> Array:
	var l: Array = []
	for mid in oturum:
		if int(oturum[mid]["token"]) > 0:
			l.append([String(mid), int(oturum[mid]["token"])])
	l.sort_custom(func(a, b): return a[1] > b[1] if a[1] != b[1] else String(a[0]) < String(b[0]))
	return l.slice(0, 5)

## "≈1,2M · %18"
static func token_pay(t: int, top: int) -> String:
	return "%s · %s" % [Bekleme.token_metni(t), yuzde(float(t) / float(top) if top > 0 else 0.0)]

func _tok_kutu(c: CanvasItem, r: Rect2, sayi: String, etiket: String, kucuk: String) -> void:
	Yazi.kutu(c, r, KAGIT2, 8.0, Color("c9bfa6"), 1.5)
	var tx := r.position.x + 8.0
	var ty := r.position.y + 5.0
	Yazi.yaz(c, sayi, Vector2(tx, ty), 17, YAZI, KAGIT2, r.size.x - 12.0)
	ty += Yazi.yuk(17)
	Yazi.yaz(c, etiket, Vector2(tx, ty), 11, SOLUK, KAGIT2, r.size.x - 12.0)
	ty += Yazi.yuk(11)
	Yazi.yaz(c, kucuk, Vector2(tx, ty), 11, SOLUK, KAGIT2, r.size.x - 12.0)

func _tok_cubuk(c: CanvasItem, x: float, y: float, bw: float, oran: float, renk: Color) -> void:
	Yazi.kutu(c, Rect2(x, y, bw, 8), Color("d9cfb4"), 4.0)
	if oran > 0.0:
		Yazi.kutu(c, Rect2(x, y, maxf(8.0, bw * clampf(oran, 0.0, 1.0)), 8), renk, 4.0)

## Etiket (sol) + "≈X · %Y" (sağ) + altında çubuk; dönen y.
func _tok_satir(c: CanvasItem, x: float, y: float, bw: float, ad: String, t: int, top: int, renk: Color) -> float:
	var sag := token_pay(t, top)
	var sw := Yazi.olc(sag, 12)
	Yazi.yaz(c, ad, Vector2(x, y), 13, YAZI, KAGIT, bw - sw - 10.0)
	Yazi.yaz(c, sag, Vector2(x + bw - sw, y + 1), 12, SOLUK, KAGIT)
	y += Yazi.yuk(13) + 2.0
	_tok_cubuk(c, x, y, bw, float(t) / float(top) if top > 0 else 0.0, renk)
	return y + 8.0 + 8.0

func _token_ciz(c: CanvasItem, x: float, y: float, bw: float) -> float:
	if _tok.is_empty():
		return y
	var bu: Dictionary = _tok["bu"]
	var ha: Dictionary = _tok["ha"]
	var top: int = int(bu["toplam"]["token"])
	# --- bugün / bu hafta
	y = baslik(c, Dil.t("TOKEN · bugün ve bu hafta"), x, y, bw)
	var tw := (bw - 6.0) * 0.5
	var kh := 8.0 + Yazi.yuk(17) + Yazi.yuk(11) * 2.0 + 6.0
	_tok_kutu(c, Rect2(x, y, tw, kh), Bekleme.token_metni(top), Dil.t("token bugün"), Dil.t("önbellek %s") % Bekleme.token_metni(int(bu["toplam"]["cr"])))
	_tok_kutu(c, Rect2(x + tw + 6.0, y, tw, kh), Bekleme.token_metni(int(ha["toplam"]["token"])), Dil.t("token bu hafta"), Dil.t("önbellek %s") % Bekleme.token_metni(int(ha["toplam"]["cr"])))
	y += kh + 6.0
	Yazi.yaz(c, Dil.t("token = giriş + önbelleğe yazma + çıktı"), Vector2(x, y), 11, SOLUK, KAGIT, bw)
	y += Yazi.yuk(11) + 10.0
	if top <= 0:
		Yazi.yaz(c, Dil.t("Bugün token kaydı yok."), Vector2(x, y), 12, SOLUK, KAGIT, bw)
		return y + 26.0
	# --- yönetici / işçi
	y = baslik(c, Dil.t("YÖNETİCİ / İŞÇİ · bugün"), x, y, bw)
	var yt := int(bu["yonetici"]["token"])
	var it := int(bu["isci"]["token"])
	var yo := float(yt) / float(top)
	Yazi.kutu(c, Rect2(x, y, bw, 12), SEN_RENK, 6.0)
	if yo > 0.0:
		Yazi.kutu(c, Rect2(x, y, maxf(12.0, bw * yo), 12), EKIP_RENK, 6.0)
	y += 12.0 + 4.0
	var yl := Dil.t("Yönetici %s") % yuzde(yo)
	var il := Dil.t("İşçi %s") % yuzde(float(it) / float(top))
	Yazi.kutu(c, Rect2(x, y + 2, 12, 12), EKIP_RENK, 3.0)
	var lx := x + 16.0 + Yazi.yaz(c, yl, Vector2(x + 16.0, y), 12, YAZI, KAGIT) + 14.0
	Yazi.kutu(c, Rect2(lx, y + 2, 12, 12), SEN_RENK, 3.0)
	Yazi.yaz(c, il, Vector2(lx + 16.0, y), 12, YAZI, KAGIT)
	y += Yazi.yuk(12) + 12.0
	# --- modeller
	y = baslik(c, Dil.t("MODELLER · bugün"), x, y, bw)
	var mod: Dictionary = bu["model"]
	for mk in ["fable", "opus", "sonnet", "haiku", "diger"]:
		if not mod.has(mk) or int(mod[mk]["token"]) <= 0:
			continue
		y = _tok_satir(c, x, y, bw, mk.capitalize() if mk != "diger" else Dil.t("Diğer"), int(mod[mk]["token"]), top, Modeller.MODEL_RENK.get(mk, Color("9aa0ad")).darkened(0.1))
	y += 4.0
	# --- en çok harcayan oturumlar
	y = baslik(c, Dil.t("EN ÇOK HARCAYAN OTURUMLAR · bugün"), x, y, bw)
	for e in _tok.get("sirali_oturum", []):
		y = _tok_satir(c, x, y, bw, String(_tok["ad"].get(e[0], String(e[0]).substr(0, 8))), int(e[1]), top, EKIP_RENK)
	y += 4.0
	# --- şeritler (direktörlü kat)
	var sr: Dictionary = _tok.get("serit", {})
	if not sr.is_empty():
		y = baslik(c, Dil.t("ŞERİTLER · bugün"), x, y, bw)
		var kt := 0
		for k in sr:
			kt += int(sr[k]["token"])
		var anahtarlar: Array = sr.keys()
		anahtarlar.sort_custom(func(a, b): return int(sr[a]["token"]) > int(sr[b]["token"]))
		for k in anahtarlar:
			y = _tok_satir(c, x, y, bw, serit_adi(String(k)), int(sr[k]["token"]), kt, Color("8656d2") if String(k) == Zincir.SERIT_DIREKTOR else EKIP_RENK)
		Yazi.yaz(c, Dil.t("Direktör: %s") % token_pay(int(_tok["dir_token"]), kt), Vector2(x, y), 12, SOLUK, KAGIT, bw)
		y += Yazi.yuk(12) + 12.0
	return y
