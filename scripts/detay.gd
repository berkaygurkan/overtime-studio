class_name Detay
extends Control
## Seviye 3 — Oturum detayı: opak kâğıt "dosya kartı" (koyu yazı açık zeminde; asla karışmaz). Diorama arkada görünür kalır.
## goster(m, now) · guncelle(m, now) · kaydir(dir) · hedef_at(p) · ilerle(n) ; statik: fmt_dur, kat_sayilari

const W := 420
const H := 660
const KART := Rect2(18, 190, 384, 456)
const KENAR := 14.0
const SEKME_H := 24.0
const YAZI := Color("2a2433")
const SOLUK := Color("5a4a6a")
const KAGIT := Color("f6f0e1")
const KAGIT2 := Color("ece3cd")
const BOSVER_R := Rect2(212, 168, 190, 24)   ## bekleyen oturum için "Boşver" düğmesi (sekmenin sağı)   # dil: yok
const KAPAT_R := Rect2(KART.end.x - 32, KART.position.y + 8, 24, 24)   ## oturum dosyasını kapatan × düğmesi (sağ üst)   # dil: yok
const MESAJ_SATIR := 14                ## Son ajan mesajı en çok bu kadar satır (kalanı Kaydirici ile zaten kayar)   # dil: yok

const ALT_MAX := 6                    ## v10.2b: "ALT OTURUMLAR" en çok bu kadar satır (kalanı "+N daha · Ekip ağacı")   # dil: yok
const BAGLI_RENK := Color("2a4a8a")   ## "Bağlı:" bağlantı yazısı (kâğıt üstünde >= 4,5)   # dil: yok
const GRI := Color("6b6b6b")          ## bağlantısız üst başlığı (kâğıt üstünde >= 4,5)   # dil: yok
const GRI_SATIR := Color("5f5f5f")    ## arşivdeki alt oturum satırı (KAGIT2 ve hover zemininde >= 4,5)   # dil: yok

var app: Node = null            ## v10.2b: üst/alt oturum arama (uygulama.zincir_ust / zincir_cocuklar); yoksa zincir bölümleri çizilmez
var m: Dictionary = {}
var now := 0.0
var kay := Kaydirici.new()
var scroll: float:
	get: return kay.ofs
	set(v): kay.ofs = v
var max_scroll: float:
	get: return kay.maks()
var _ic: Control
var _kapat_katman: Control
var _frame := 0
var hover := "":                 ## uygulama.gd: üstündeki hedefin kimliği (düğme vurgusu)
	set(v):
		if hover == v:
			return
		hover = v
		queue_redraw()
		if _kapat_katman != null:
			_kapat_katman.queue_redraw()
var direktor_cip_r := Rect2()    ## v10.1b: başlıktaki "★ Studio Director" çipi (yoksa boş; test)
var model_cip_r := Rect2()       ## v10.1b: müdür başlığındaki model çipi (test)
var _hedefler: Array = []        ## v8 B2: {r (uygulama koordinatı), tip: "isci"|"kariyer_link", ...}: işçi satırı / müdür "Kariyer" bağlantısı
var bagli_r := Rect2()           ## v10.2b test: "Bağlı:" satırı (_ic yerel; yoksa boş)   # dil: yok
var alt_rect := {}               ## v10.2b test: {alt mid: Rect2 (_ic yerel)}
var alt_say := 0                 ## v10.2b test: ALT OTURUMLAR başlığındaki N
var isci_rect := {}             ## v9.5b test/ölçüm: {işçi id: {chip, satirlar: [Rect2], satir}} (_ic yerel koordinatı)

func _init() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	_ic = Control.new()
	_ic.position = KART.position + Vector2(0, SEKME_H * 0.0 + 6.0)
	_ic.size = KART.size - Vector2(0, 12)
	_ic.clip_contents = true
	_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ic.draw.connect(_ic_ciz)
	add_child(_ic)
	_kapat_katman = Control.new()
	_kapat_katman.size = Vector2(W, H)
	_kapat_katman.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kapat_katman.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kapat_katman.draw.connect(_kapat_ciz)
	add_child(_kapat_katman)
	kay.degisti = func(): _ic.queue_redraw()

func goster(mm: Dictionary, nw: float) -> void:
	m = mm
	now = nw
	scroll = 0.0
	queue_redraw()
	_ic.queue_redraw()
	if _kapat_katman != null:
		_kapat_katman.queue_redraw()

func guncelle(mm: Dictionary, nw: float) -> void:
	m = mm
	now = nw
	queue_redraw()
	_ic.queue_redraw()
	if _kapat_katman != null:
		_kapat_katman.queue_redraw()

func kaydir(dir: int) -> void:
	kay.tekerlek(dir)
	_ic.queue_redraw()

func ilerle(n: int) -> void:
	_frame = n
	for w in m.get("workers", []):
		if w.get("state", "") == "working":
			_ic.queue_redraw()
			return

func bosver_aktif() -> bool:
	return not m.is_empty() and String(m.get("state", "")) == "waiting"

func hedef_at(p: Vector2) -> Dictionary:
	if m.is_empty():
		return {}
	if KAPAT_R.has_point(p):
		return {"tip": "detay_kapat", "kimlik": "detay_kapat", "nokta": KAPAT_R.position}
	if bosver_aktif() and BOSVER_R.has_point(p):
		return {"tip": "bosver", "kimlik": "bosver", "nokta": BOSVER_R.position}
	if _ic != null and Rect2(_ic.position, _ic.size).has_point(p):
		for h in _hedefler:
			if (h["r"] as Rect2).has_point(p):
				return h
	if KART.grow(0).has_point(p):
		return {"tip": "pasif", "kimlik": "pasif"}
	return {}

func _hedef_ekle(r: Rect2, h: Dictionary) -> void:
	h["r"] = Rect2(r.position + _ic.position, r.size)
	h["nokta"] = (h["r"] as Rect2).position
	_hedefler.append(h)

# ---------------------------------------------------------------- yardımcılar
static func fmt_dur(sec: float) -> String:
	var s := int(maxf(sec, 0.0))
	if s < 60:
		return Dil.t("%d sn") % s
	if s < 3600:
		return Dil.t("%d dk") % (s / 60)
	return Dil.t("%d sa %d dk") % [s / 3600, (s % 3600) / 60]

## "3 çalışıyor · 2 işçi" özeti (tekil için ayrı kalıp: "1 worker").
static func isci_ozet(calisan: int, isci: int) -> String:
	if isci == 1:
		return Dil.t("%d çalışıyor · 1 işçi") % calisan
	return Dil.t("%d çalışıyor · %d işçi") % [calisan, isci]

## Sayıların tek tanımı: oturum = arşivde olmayan müdür; çalışıyor = çalışan/izleyen müdür + çalışan işçi; işçi = toplam işçi.
static func kat_sayilari(f: Dictionary) -> Dictionary:
	var o := 0
	var c := 0
	var i := 0
	var b := 0
	for mm in f.get("managers", []):
		var st: String = mm.get("state", "idle")
		if st == "away":
			continue
		o += 1
		if st == "working" or st == "delegating":
			c += 1
		if st == "waiting":
			b += 1
		for w in mm.get("workers", []):
			i += 1
			if w.get("state", "") == "working":
				c += 1
	return {"oturum": o, "calisan": c, "isci": i, "bekleyen": b}

# ---------------------------------------------------------------- çizim
func _draw() -> void:
	if m.is_empty():
		return
	# gölge + kart + dosya sekmesi
	Yazi.kutu(self, Rect2(KART.position + Vector2(3, 5), KART.size), Color(0, 0, 0, 0.35), 12.0)
	var sekme := Rect2(KART.position.x + 14, KART.position.y - SEKME_H + 4, 150, SEKME_H)
	Yazi.kutu(self, sekme, Color("e8c46a"), 8.0, YAZI, 2.0)
	Yazi.kutu(self, KART, KAGIT, 12.0, YAZI, 2.0)
	Yazi.kutu(self, Rect2(sekme.position + Vector2(2, 14), Vector2(sekme.size.x - 4, 12)), Color("e8c46a"), 0.0)
	Yazi.yaz(self, Dil.t("OTURUM DOSYASI"), sekme.position + Vector2(10, 3), 12, YAZI, Color("e8c46a"))
	if bosver_aktif():
		var hv := hover == "bosver"
		var bg := Color("34406a") if hv else Yazi.KOYU
		Yazi.kutu(self, BOSVER_R, bg, 8.0, Color("ffd23f"), 1.5)
		Yazi.ikon(self, "x", BOSVER_R.position + Vector2(14, 12), 4.2, Color("ffd23f"))
		Yazi.yaz(self, Dil.t("Boşver (cevap gerekmiyor)"), BOSVER_R.position + Vector2(27, 3), 12, Color.WHITE, bg, BOSVER_R.size.x - 32.0)

func _kapat_ciz() -> void:
	if m.is_empty():
		return
	var hv := hover == "detay_kapat"
	var bg := Color("c0392b") if hv else Yazi.KOYU
	var c := Color.WHITE if hv else Color("ffd24a")
	Yazi.kutu(_kapat_katman, KAPAT_R, bg, 6.0, c, 1.5)
	Yazi.ikon(_kapat_katman, "x", KAPAT_R.get_center(), 5.0, c, bg)

func _ic_ciz() -> void:
	if m.is_empty():
		return
	var c := _ic
	_hedefler.clear()
	isci_rect.clear()
	var x := KENAR
	var bw := KART.size.x - KENAR * 2.0 - 6.0
	var y := 8.0 - scroll
	var st: String = m.get("state", "idle")
	var mad := String(m.get("ad", ""))
	if mad != "":
		var kl := Dil.t("Kariyer ›")
		var klw := Yazi.olc(kl, 12) + 16.0
		var kr := Rect2(x + bw - klw - 30.0, y - 2.0, klw, Yazi.yuk(12) + 4.0)
		var khv := hover == "kariyer_link"
		var kbg := Color("34406a") if khv else Yazi.KOYU
		Yazi.kutu(c, kr, kbg, 7.0, Color("ffd24a"), 1.5)
		Yazi.yaz(c, kl, kr.position + Vector2(8, 2), 12, Color.WHITE, kbg)
		_hedef_ekle(kr, {"tip": "kariyer_link", "ad": String(m.get("kisi_ad", mad)), "tur": "mudur", "kimlik": "kariyer_link"})
		# v10.1b: başlık satırı = ad (· rol) + [direktör çipi] + model çipi (tüm müdürlerde; işçi satırıyla aynı stil)
		var mmd := String(m.get("model", ""))
		var mmd_w := (Yazi.olc(mmd.capitalize(), 11) + 10.0 + 8.0) if mmd != "" else 0.0
		var bos_w := bw - klw - 38.0 - mmd_w
		var bx := x
		direktor_cip_r = Rect2()
		model_cip_r = Rect2()
		if bool(m.get("direktor", false)):
			bx += Yazi.yaz(c, mad, Vector2(x, y), 13, Color("8a5a00"), KAGIT, maxf(bos_w - 60.0, 40.0)) + 8.0
			direktor_cip_r = Yazi.plaka(c, "★ " + Dil.t("Stüdyo Direktörü"), Vector2(bx, y - 1.0), 12, Modeller.DIREKTOR_ALTIN, Modeller.DIREKTOR_MOR_KOYU, Vector2(7, 1), 6.0)
			bx += direktor_cip_r.size.x + 8.0
		else:
			bx += Yazi.yaz(c, mad, Vector2(x, y), 13, Color("8a5a00"), KAGIT, bos_w) + 8.0
		if mmd != "":
			var mrc: Color = Modeller.MODEL_RENK.get(mmd, Color("9aa0ad"))
			model_cip_r = Yazi.plaka(c, mmd.capitalize(), Vector2(bx, y + 1.0), 11, Yazi.yazi_rengi(mrc), mrc, Vector2(5, 0), 4.0)
		y += Yazi.yuk(13) + 3.0
		# v10.2: ikincil satır "kişi adı · rol" (ad kişi adıyla aynıysa yalnız rol)
		var kisi := String(m.get("kisi_ad", ""))
		var rol_t := String(m.get("rol", Dil.t("Müdür")))
		var ikinci := rol_t if kisi == "" or kisi == mad else "%s · %s" % [kisi, rol_t]
		Yazi.yaz(c, ikinci, Vector2(x, y), 11, Color("8a5a00"), KAGIT, bw)
		y += Yazi.yuk(11) + 3.0
	y = _bagli_satiri(c, x, y, bw)
	var ana := String(m.get("guncel_is", ""))
	if ana == "":
		ana = String(m.get("title", Dil.t("(adsız)")))
	var aw := bw - 30.0 if (mad == "" and y < 38.0) else bw
	for l in Yazi.sar(Yazi.duz(ana), 17, aw, 3):
		Yazi.yaz(c, String(l), Vector2(x, y), 17, YAZI, KAGIT)
		y += Yazi.yuk(17) + 1.0
	var bas_t := Yazi.duz(String(m.get("title", "")))
	if bas_t != "" and bas_t != Yazi.duz(ana):
		Yazi.yaz(c, Dil.t("Sohbet başlığı: ") + bas_t, Vector2(x, y), 11, SOLUK, KAGIT, bw)
		y += Yazi.yuk(11) + 2.0
	if String(m.get("provider", "claude")) != "claude":
		var prov_k := String(m.get("provider", "claude"))
		var pr_r := Yazi.saglayici_rozeti(c, prov_k, Vector2(x, y - 1.0), 11, false)
		var px_x := pr_r.end.x + 8.0 if pr_r.size.x > 0.0 else x
		if String(m.get("destek", "")) == "temel":
			Yazi.yaz(c, Dil.t("temel izleme"), Vector2(px_x, y), 11, SOLUK, KAGIT, bw - (px_x - x))
		y += Yazi.yuk(11) + 4.0
	y += 6.0
	var yas := Bekleme.yas_sn(m)
	var chip: Rect2
	if st == "waiting" and yas >= 0.0:   # v10a: "Seni bekliyor · 14 dk" (yaşa göre kehribar tonu)
		chip = Yazi.cip_metin(c, st, Bekleme.bekliyor_metni(m), Vector2(x, y), 13, Bekleme.renk(yas), bw)
	else:
		chip = Yazi.cip(c, st, Vector2(x, y), 13)
	var la := float(m.get("last_active", now))
	Yazi.yaz(c, Dil.t("son hareket %s önce") % fmt_dur(now - la), Vector2(x + chip.size.x + 10.0, y + 3.0), 12, SOLUK, KAGIT, bw - chip.size.x - 10.0)
	y += chip.size.y + 10.0
	y = _baglam_arka(c, x, y, bw)
	y = _skiller_ciz(c, x, y, bw)
	if st == "waiting":
		y = _karar_kutusu(c, x, y, bw, ana)
	y = _claude_dugmeleri(c, x, y, bw)
	var step := String(m.get("current_step", ""))
	if step != "":
		Yazi.ikon(c, "play", Vector2(x + 7, y + 9), 6.0, Color("1f7a45"))
		for l in Yazi.sar(Yazi.duz(step), 13, bw - 22.0, 2):
			Yazi.yaz(c, String(l), Vector2(x + 20, y), 13, YAZI, KAGIT)
			y += Yazi.yuk(13)
		y += 8.0
	var plan: Array = m.get("plan", [])
	if plan.size() > 0:
		y = _baslik(c, Dil.t("PLAN  %d/%d") % [int(m.get("plan_done", 0)), int(m.get("plan_total", plan.size()))], x, y, bw)
		for p in plan:
			var ps: String = p.get("status", "pending")
			var col := YAZI
			if ps == "completed":
				Yazi.ikon(c, "tik", Vector2(x + 7, y + 9), 5.0, Color("1f7a45"))
				col = SOLUK
			elif ps == "in_progress":
				Yazi.ikon(c, "play", Vector2(x + 7, y + 9), 5.0, Color("b0620a"))
			else:
				c.draw_arc(Vector2(x + 7, y + 9), 4.5, 0, TAU, 14, SOLUK, 1.8, true)
			for l in Yazi.sar(Yazi.duz(String(p.get("content", ""))), 12, bw - 24.0, 2):
				Yazi.yaz(c, String(l), Vector2(x + 22, y), 12, col, KAGIT)
				y += Yazi.yuk(12)
			y += 4.0
		y += 4.0
	var txt := String(m.get("son_mesaj", ""))   # v9.4: son asistan turunun tam metni (okuyucu, ≤1500 karakter)
	if txt == "":
		txt = String(m.get("recap", ""))
	if txt == "":
		txt = String(m.get("last_text", ""))
	if txt != "":
		y = _baslik(c, Dil.t("AJANIN SON MESAJI"), x, y, bw)
		var kalan := MESAJ_SATIR
		var ham_satir := Yazi.duz_satirli(txt).split("\n")
		for hi in ham_satir.size():
			var hl := String(ham_satir[hi])
			if kalan <= 0:
				break
			if hl == "":
				y += Yazi.yuk(12) * 0.5   # boş satır: yarım satır boşluk (satır hakkı harcamaz)
				continue
			var mdd := hl.begins_with("• ")
			var gov := hl.substr(2) if mdd else hl
			var gir := Yazi.olc("• ", 12) if mdd else 0.0
			var daha := false
			for j in range(hi + 1, ham_satir.size()):
				if String(ham_satir[j]) != "":
					daha = true
					break
			var lines: Array = Yazi.sar(gov, 12, bw - gir, kalan)
			# bütçe bu satırla bitiyor ve altta metin var: son görünen satır "…" ile bitsin
			if daha and lines.size() >= kalan and not String(lines[kalan - 1]).ends_with("…"):
				lines[kalan - 1] = Yazi.kisalt(String(lines[kalan - 1]) + " …", 12, bw - gir)
			for li in lines.size():
				if mdd and li == 0:
					Yazi.yaz(c, "•", Vector2(x, y), 12, YAZI, KAGIT)
				Yazi.yaz(c, String(lines[li]), Vector2(x + gir, y), 12, YAZI, KAGIT)
				y += Yazi.yuk(12)
				kalan -= 1
		y += 10.0
	var ws: Array = m.get("workers", [])
	y = _baslik(c, Dil.t("İŞÇİLER · %d") % ws.size(), x, y, bw)
	if ws.is_empty():
		Yazi.yaz(c, Dil.t("Bu oturumun işçisi yok."), Vector2(x, y), 12, SOLUK, KAGIT)
		y += 22.0
	for w in ws:
		y = _isci_karti(c, w, x, y, bw)
	y = _alt_oturumlar(c, x, y, bw)
	var toplam := y + scroll + 10.0
	var gorunur := _ic.size.y
	var org := _ic.position
	kay.adim = 36.0
	kay.duzen(Rect2(org, _ic.size), Rect2(org.x + _ic.size.x - Kaydirici.BAR_W - 2.0, org.y + 2.0, Kaydirici.BAR_W, gorunur - 4.0), toplam, gorunur)
	kay.ciz(c, org, Color(0.16, 0.14, 0.2, 0.12), Color(0.16, 0.14, 0.2, 0.5), Color(0.16, 0.14, 0.2, 0.8))

## v10a: arka plan komutu etiketi + bağlam halkası/cümlesi (müdür başlığında). Alanlar yoksa hiçbir şey çizilmez, y değişmez.
func _baglam_arka(c: CanvasItem, x: float, y: float, bw: float) -> float:
	if bool(m.get("arka_plan", false)):
		var pr := Yazi.plaka(c, Yazi.arka_plan(), Vector2(x, y), 12, Color("dfe6ff"), Color("2e3a5e"), Vector2(8, 2), 8.0, bw, Color("6f86c8"))
		y += pr.size.y + 6.0
	var b: Dictionary = m.get("baglam", {})
	if not b.is_empty():
		var h := Yazi.yuk(12) + 4.0
		Bekleme.halka_ciz(c, Vector2(x + 8.0, y + h * 0.5), 6.5, b, 2.6)
		var devir := String(b.get("seviye", "")) == "devir"
		var t := Bekleme.baglam_metni(b)
		var tx := x + 22.0
		if devir:
			var bgc := Bekleme.BAGLAM_DEVIR
			Yazi.plaka(c, t, Vector2(tx, y), 12, Yazi.yazi_rengi(bgc), bgc, Vector2(7, 2), 7.0, bw - 22.0)
		else:
			Yazi.yaz(c, t, Vector2(tx, y + 2.0), 12, YAZI, KAGIT, bw - 22.0)
		y += h + 8.0
	return y


func _skiller_ciz(c: CanvasItem, x: float, y: float, bw: float) -> float:
	var sks: Array = m.get("skills", []) if m.get("skills") is Array else []
	if sks.is_empty():
		var ak := String(m.get("active_skill", "")).strip_edges()
		if ak == "":
			return y
		sks = [ak]
	var ak_ad := String(m.get("active_skill", ""))
	y = _baslik(c, Dil.t("BECERİLER"), x, y, bw)
	var cx := x
	var cy := y
	var ch := Yazi.yuk(11) + 6.0
	for s in sks:
		var ad := String(s).strip_edges()
		if ad == "":
			continue
		var aktif := (ad == ak_ad)
		var metin := ("★ " if aktif else "") + ad
		var w := Yazi.olc(metin, 11) + 14.0
		if cx > x and cx + w > x + bw:
			cx = x
			cy += ch + 5.0
		var r := Rect2(cx, cy, minf(w, bw), ch)
		var bg := Color("3b2c59") if aktif else Color("272136")
		var kenar := Color("ffd24a") if aktif else Color("8f73c7")
		Yazi.kutu(c, r, bg, 6.0, kenar, 1.5 if aktif else 1.0)
		Yazi.yaz(c, metin, r.position + Vector2(7, 2), 11, Color("ffe799") if aktif else Color("e5dcff"), bg, r.size.x - 10.0)
		cx += r.size.x + 6.0
	return cy + ch + 10.0

## v9.3: bekleyen oturumun kararı, özet hâlinde: soru (başlıkta yoksa, en çok 2 satır) + seçenek çipleri + tek cümle bağlam.
static func secenek_temiz(s: String) -> String:
	var t := Yazi.duz(s).strip_edges()
	for ek in [" (Recommended)", " (recommended)", " (Önerilen)", " (önerilen)"]:   # dil: yok (Claude seçenek ekleri)
		t = t.trim_suffix(ek)
	return t

func _karar_kutusu(c: CanvasItem, x: float, y: float, bw: float, ana: String) -> float:
	var soru := Yazi.duz(String(m.get("soru", "")))
	var sec: Array = m.get("secenekler", [])
	var baglam := ""   # bağlam hemen alttaki SON ÖZET'te; tekrar edilmez (kullanıcı: kısa ve derli toplu)
	if soru == "" and sec.is_empty():
		return y
	var ic_x := x + 10.0
	var ic_w := bw - 20.0
	# önce yüksekliği ölç (kutu arkadan çizilir)
	var satirlar: Array = []
	if soru != "" and soru != Yazi.duz(ana):
		satirlar = Yazi.sar(soru, 13, ic_w, 2)
	var cipler: Array = []   # [Rect2 (yerel), metin, ilk]
	var cx := 0.0
	var cy := 0.0
	var ch := Yazi.yuk(12) + 6.0
	for i in sec.size():
		var et := Yazi.kisalt(secenek_temiz(String(sec[i])), 12, ic_w - 18.0)
		var w := Yazi.olc(et, 12) + 18.0
		if cx > 0.0 and cx + w > ic_w:
			cx = 0.0
			cy += ch + 5.0
		cipler.append([Rect2(cx, cy, w, ch), et, i == 0, secenek_temiz(String(sec[i]))])
		cx += w + 6.0
	var cip_h := (cy + ch + 4.0) if not cipler.is_empty() else 0.0
	var bag_satir: Array = Yazi.sar(baglam, 11, ic_w, 2) if baglam != "" else []
	var h := 8.0 + Yazi.yuk(11) + 4.0 + satirlar.size() * (Yazi.yuk(13) + 1.0) + (4.0 if not satirlar.is_empty() else 0.0) + cip_h + bag_satir.size() * Yazi.yuk(11) + 8.0
	var kutu := Rect2(x, y, bw, h)
	Yazi.kutu(c, kutu, Color("fff1cc"), 9.0, Color("f5b83d"), 2.0)
	var yy := y + 8.0
	Yazi.yaz(c, Dil.t("SENİN KARARIN"), Vector2(ic_x, yy), 11, Color("8a5a00"), Color("fff1cc"))
	yy += Yazi.yuk(11) + 4.0
	for l in satirlar:
		Yazi.yaz(c, String(l), Vector2(ic_x, yy), 13, YAZI, Color("fff1cc"))
		yy += Yazi.yuk(13) + 1.0
	if not satirlar.is_empty():
		yy += 4.0
	for cp in cipler:
		var r: Rect2 = cp[0]
		var rr := Rect2(Vector2(ic_x, yy) + r.position, r.size)
		var chv := hover == "cevap_chip:%s" % String(cp[3])
		var bg := Color("f5b83d") if bool(cp[2]) else Color("ffffff")
		if chv:
			bg = bg.darkened(0.12)
		_hedef_ekle(rr, {"tip": "cevap_chip", "etiket": String(cp[3]), "kimlik": "cevap_chip:%s" % String(cp[3])})
		Yazi.kutu(c, rr, bg, 7.0, Color("8a5a00"), 1.5)
		Yazi.yaz(c, String(cp[1]), rr.position + Vector2(9, 3), 12, YAZI, bg)
	yy += cip_h
	for l in bag_satir:
		Yazi.yaz(c, String(l), Vector2(ic_x, yy), 11, SOLUK, Color("fff1cc"))
		yy += Yazi.yuk(11)
	return y + h + 10.0

## v10.2b: başlık altı "Bağlı: ★ Direktör" (üst başka kattaysa "<kat> · <ad>"). Üst veride yoksa gri başlık, tıklanmaz.
func _bagli_satiri(c: CanvasItem, x: float, y: float, bw: float) -> float:
	bagli_r = Rect2()
	if String(m.get("ust", "")) == "":
		return y
	var u: Dictionary = app.call("zincir_ust", m) if app != null and app.has_method("zincir_ust") else {}
	var um: Dictionary = u.get("m", {})
	var etiket := Dil.t("Bağlı: ")
	var px := 12
	var h := Yazi.yuk(px) + 4.0
	if um.is_empty():
		var bt := Yazi.duz(String(m.get("ust_baslik", "")))
		if bt == "":
			return y
		Yazi.yaz(c, etiket + bt, Vector2(x, y), px, GRI, KAGIT, bw)
		return y + h + 2.0
	var ad := String(um.get("ad", ""))
	var kat := String(u.get("kat", ""))
	if kat != "":
		ad = "%s · %s" % [kat, ad]
	var yildiz := bool(um.get("direktor", false)) or String(um.get("rutbe", "")) == "direktor"
	var ew := Yazi.olc(etiket, px)
	var yw := 16.0 if yildiz else 0.0
	var r := Rect2(x - 4.0, y - 1.0, minf(ew + yw + Yazi.olc(ad, px) + 14.0, bw + 4.0), h)
	var hv := hover == "ust"
	if hv:
		Yazi.kutu(c, r, Color("e4d9bd"), 6.0)
	var tx := x
	tx += Yazi.yaz(c, etiket, Vector2(tx, y), px, SOLUK, Color("e4d9bd") if hv else KAGIT)
	if yildiz:
		Yazi.ikon(c, "yildiz", Vector2(tx + 6.0, y + h * 0.5 - 1.0), 5.5, Color("8a5a00"))
		tx += yw
	Yazi.yaz(c, ad, Vector2(tx, y), px, BAGLI_RENK, Color("e4d9bd") if hv else KAGIT, maxf(x + bw - tx, 40.0))
	bagli_r = r
	_hedef_ekle(r, {"tip": "ust", "mid": String(um.get("id", "")), "kimlik": "ust"})
	return y + h + 2.0

## v10.2b: kartın sonu "ALT OTURUMLAR · N": en çok ALT_MAX satır (durum hapı · ad · yaş), etkin önce sonra son etkin; arşivdekiler gri. Fazlası "+N daha · Ekip ağacı".
func _alt_oturumlar(c: CanvasItem, x: float, y: float, bw: float) -> float:
	alt_rect.clear()
	alt_say = 0
	if app == null or not app.has_method("zincir_cocuklar") or String(m.get("local_id", "")) == "":
		return y
	var liste: Array = app.call("zincir_cocuklar", m)
	if liste.is_empty():
		return y
	alt_say = liste.size()
	var simdi := Bekleme.simdi()
	liste.sort_custom(func(a, b):
		var ea := String((a["m"] as Dictionary).get("state", "")) in ["working", "delegating", "waiting"]
		var eb := String((b["m"] as Dictionary).get("state", "")) in ["working", "delegating", "waiting"]
		if ea != eb:
			return ea
		return float((a["m"] as Dictionary).get("last_active", 0.0)) > float((b["m"] as Dictionary).get("last_active", 0.0)))
	y += 4.0
	y = _baslik(c, Dil.t("ALT OTURUMLAR · %d") % liste.size(), x, y, bw)
	for i in mini(liste.size(), ALT_MAX):
		var cm: Dictionary = liste[i]["m"]
		var mid := String(cm.get("id", ""))
		var arsiv := Zincir.arsivde_mi(cm, simdi)
		var st := String(cm.get("state", "idle"))
		var h := Yazi.yuk(11) + 4.0 + 8.0
		var r := Rect2(x, y, bw, h)
		var hv := hover == "alt:" + mid
		var bg := Color("e4d9bd") if hv else KAGIT2
		Yazi.kutu(c, r, bg, 7.0, Color("c9bfa6"), 1.0)
		var cp := Yazi.cip(c, st, Vector2(x + 6.0, y + 4.0), 11, false)
		var ys := Bekleme.yas_metni(Bekleme.yas_sn(cm)) if st == "waiting" and Bekleme.yas_sn(cm) >= 0.0 else Bekleme.yas_metni(maxf(simdi - float(cm.get("last_active", simdi)), 0.0))
		var yw := Yazi.olc(ys, 11)
		var fg := GRI_SATIR if arsiv else YAZI
		var tx := x + 6.0 + cp.size.x + 8.0
		Yazi.yaz(c, ys, Vector2(x + bw - yw - 8.0, y + 6.0), 11, fg if arsiv else SOLUK, bg)
		var ad := String(cm.get("ad", ""))
		var kat := String(liste[i].get("kat", ""))
		if kat != "":
			ad = "%s · %s" % [kat, ad]
		Yazi.yaz(c, ad, Vector2(tx, y + 5.0), 12, fg, bg, maxf(x + bw - yw - 16.0 - tx, 40.0))
		alt_rect[mid] = r
		_hedef_ekle(r, {"tip": "alt", "mid": mid, "kimlik": "alt:" + mid})
		y += h + 4.0
	if liste.size() > ALT_MAX:
		var t := Dil.t("+%d daha · Ekip ağacı") % (liste.size() - ALT_MAX)
		var r2 := Rect2(x, y, minf(Yazi.olc(t, 12) + 16.0, bw), Yazi.yuk(12) + 6.0)
		var hv2 := hover == "ekip"
		var bg2 := Color("34406a") if hv2 else Yazi.KOYU
		Yazi.kutu(c, r2, bg2, 7.0, Color("ffd24a"), 1.5)
		Yazi.yaz(c, t, r2.position + Vector2(8, 3), 12, Color.WHITE, bg2, r2.size.x - 12.0)
		_hedef_ekle(r2, {"tip": "ekip", "kat_key": String(app.call("kat_key_of", String(m.get("id", "")))), "kimlik": "ekip"})
		y += r2.size.y + 6.0
	return y

func _baslik(c: CanvasItem, t: String, x: float, y: float, bw: float) -> float:
	Yazi.yaz(c, t, Vector2(x, y), 12, SOLUK, KAGIT)
	c.draw_rect(Rect2(x, y + Yazi.yuk(12) + 1.0, bw, 1.5), Color("c9bfa6"))
	return y + Yazi.yuk(12) + 7.0

## v9.5b: işçi satırı. Üst satır: ad · ünvan · model (solda), durum hapı (sağ üst köşede, sabit). Görev metni hapın ALTINDA,
## tam genişlikte, en çok 2 satır (sığmazsa 2. satır "…"). Alt satır: süre · araç. Satır yüksekliği metne göre; tıklama rect'i buna uyar.
func _isci_karti(c: CanvasItem, w: Dictionary, x: float, y: float, bw: float) -> float:
	var st: String = w.get("state", "done")
	var role := Sprites.rol_of(String(w.get("type", "")))
	var anim := "bos"
	var fr := 0
	if st == "working":
		anim = "yaz"
		fr = _frame
	elif st == "stale":
		anim = "uyu"
	var tex: Texture2D = Sprites.karakter(role, anim, fr)
	var ts := tex.get_size() * 2.0
	var cx := x + 12.0 + maxf(ts.x, 34.0) + 6.0
	var metin_w := bw - (cx - x) - 10.0
	var dl: Array = Yazi.sar(Yazi.duz(String(w.get("desc", ""))), 12, metin_w, 2)
	var cip_w := Yazi.cip_metin(c, st, String(Yazi.durum(st)["ad"]), Vector2.ZERO, 11, Color(0, 0, 0, 0), 0.0, false).size.x - 2.0   # yalnız ölç
	var ust_h := maxf(Yazi.yuk(13) + 3.0, Yazi.yuk(11) + 4.0 + 2.0)
	var h := 8.0 + ust_h + dl.size() * Yazi.yuk(12) + 4.0 + Yazi.yuk(11) + 8.0
	h = maxf(h, 78.0)
	var kenar: Color = Yazi.durum(st)["renk"]
	var wad0 := String(w.get("ad", ""))
	var ihv := wad0 != "" and hover == "isci:" + String(w.get("id", ""))
	Yazi.kutu(c, Rect2(x, y, bw, h), Color("e4d9bd") if ihv else KAGIT2, 8.0, Color("1d1828") if ihv else kenar.darkened(0.25), 2.0)
	if wad0 != "":   # v8 B2: satıra tıkla → Kariyer kartı (rect satır yüksekliğine göre)
		_hedef_ekle(Rect2(x, y, bw, h), {"tip": "isci", "wid": String(w.get("id", "")), "ad": wad0, "tur": "isci", "kimlik": "isci:" + String(w.get("id", ""))})
	c.draw_texture_rect(tex, Rect2(Vector2(x + 8, y + 10), ts), false)
	var cy := y + 8.0
	var wad := String(w.get("ad", ""))
	var md := String(w.get("model", ""))
	var ad_t := wad if wad != "" else Sprites.unvan(String(w.get("type", "")))
	if md == "fable":
		ad_t = "★ " + ad_t   # v10.1b: Fable işçi (misafir direktör) adının önünde ★
	var nw := Yazi.yaz(c, ad_t, Vector2(cx, cy), 13, YAZI, KAGIT2, maxf(metin_w - cip_w - 8.0, 40.0))
	var md_w := 0.0
	if md != "":
		md_w = Yazi.olc(md.capitalize(), 11) + 10.0 + 8.0
	if wad != "":
		var uv := Sprites.unvan(String(w.get("type", "")))
		var bos := metin_w - cip_w - 8.0 - nw - 6.0 - md_w
		if Yazi.olc(uv, 11) <= bos:   # sığıyorsa ünvan da yazılır, sığmıyorsa yalnız ad
			nw += 6.0 + Yazi.yaz(c, uv, Vector2(cx + nw + 6.0, cy + 1.0), 11, SOLUK, KAGIT2)
	var pk_son := cx + nw   # v10.3 E4: adın / model plakasının sağ kenarı (tur rozeti buradan sonra)
	if md != "":
		var rc: Color = Modeller.MODEL_RENK.get(md, Color("9aa0ad"))
		var mpk := Yazi.plaka(c, md.capitalize(), Vector2(cx + nw + 8, cy + 1), 11, Yazi.yazi_rengi(rc), rc, Vector2(5, 0), 4.0)
		pk_son = mpk.end.x
	var tsay := int(w.get("tur_say", 1))
	var rzw := Yazi.olc(EkipAgaci.tur_rozet_metni(tsay), 11) + 10.0
	if tsay >= 2:
		if pk_son + 6.0 + rzw <= x + bw - 8.0 - cip_w - 6.0:
			EkipAgaci.tur_rozet_ciz(c, tsay, pk_son + 6.0 + rzw, cy + 1.0)
		else:
			EkipAgaci.tur_rozet_ciz(c, tsay, x + bw - 8.0, y + h - 22.0)   # sığmazsa alt satırın sağına
	# durum hapı: sağ üst köşeye sabit
	var cp := Yazi.cip(c, st, Vector2(x + bw - 8.0 - cip_w, y + 6.0), 11, false)
	cy += ust_h
	var satir_r: Array = []
	for l in dl:
		Yazi.yaz(c, String(l), Vector2(cx, cy), 12, YAZI, KAGIT2)
		satir_r.append(Rect2(cx, cy, Yazi.olc(String(l), 12), Yazi.yuk(12)))
		cy += Yazi.yuk(12)
	var started := float(w.get("started", now))
	var dur := (now - started) if st == "working" else (float(w.get("last_active", now)) - started)
	var lt := Serit.arac_fiil(String(w.get("last_tool", "")), String(w.get("type", "")))
	# v9.5: son araç fiili ("çalışıyor", "dosya okuyor"…) yalnız ÇALIŞAN işçide; biten/yanıtsız işçide "Bitti" hapıyla çelişmesin
	var alt := Dil.t("%s · %d araç") % [fmt_dur(dur), int(w.get("tool_count", 0))]
	if st == "working" and lt != "":
		alt += " · " + lt
	var wsk := String(w.get("active_skill", "")).strip_edges()
	if wsk != "":
		alt += " · ★ " + wsk
	Yazi.yaz(c, alt, Vector2(cx, y + h - 20), 11, SOLUK, KAGIT2, metin_w)
	isci_rect[String(w.get("id", ""))] = {"chip": cp, "satirlar": satir_r, "satir": Rect2(x, y, bw, h)}
	return y + h + 6.0

## Sağlayıcı yeteneklerine göre cevap/oturum aç düğmeleri.
func _claude_dugmeleri(c: CanvasItem, x: float, y: float, bw: float) -> float:
	var hedef: Dictionary = m.get("hedef", {})
	var cevap := bool(hedef.get("cevap_verilebilir", false))
	var ac := bool(hedef.get("acilabilir", false))
	var claude_mi := String(m.get("provider", "claude")) == "claude"
	var h := Yazi.yuk(12) + 10.0
	var w1 := floorf((bw - 8.0) * 0.64)
	var rs := [Rect2(x, y, w1, h), Rect2(x + w1 + 8.0, y, bw - w1 - 8.0, h)]
	var ets := [Dil.t("✎ Claude'a cevap yaz…") if claude_mi else Dil.t("✎ Cevap yaz…"), Dil.t("↗ Oturumu aç")]
	var kms := ["cevap_yaz", "oturum_ac"]
	var aktif := [cevap, ac]
	for i in 2:
		var r: Rect2 = rs[i]
		if aktif[i]:
			var hv := hover == String(kms[i])
			var bg := Color("34406a") if hv else Yazi.KOYU
			Yazi.kutu(c, r, bg, 8.0, Color("ffd24a"), 1.5)
			Yazi.yaz(c, String(ets[i]), r.position + Vector2(10, 5), 12, Color.WHITE, bg, r.size.x - 14.0)
			_hedef_ekle(r, {"tip": String(kms[i]), "kimlik": String(kms[i])})
		else:
			var bgp := Color(0.16, 0.14, 0.2, 0.10)
			Yazi.kutu(c, r, bgp, 8.0, Color(0.16, 0.14, 0.2, 0.30), 1.5)
			Yazi.yaz(c, String(ets[i]), r.position + Vector2(10, 5), 12, Color(0.35, 0.29, 0.42, 0.75), KAGIT, r.size.x - 14.0)
	y += h + 4.0
	if not ac:
		var uyari := Dil.t("Bu oturum Claude uygulamasında bulunamadı") if claude_mi else Dil.t("Bu oturum %s içinde açılamıyor") % OturumAdaptor.gorunen_ad(String(m.get("provider", "claude")))
		Yazi.yaz(c, uyari, Vector2(x, y), 11, SOLUK, KAGIT, bw)
		y += Yazi.yuk(11) + 4.0
	return y + 6.0
