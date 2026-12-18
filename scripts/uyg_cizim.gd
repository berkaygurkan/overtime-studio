extends "res://scripts/uyg_taban.gd"
## Uygulama katmanı 2/6: üst katman çizimi (düğmeler, ipucu, menü, hover kartı, lejant, hoş geldin kartı, ✎ Düzenle düğmesi).

# ---------------------------------------------------------------- modlar
var hover_gecikme_sn := 0.3     ## v10.1: plaza hover kartı gecikmesi (fare aynı hedefte durunca çıkar)
var _hedef_t0 := 0
var son_hover_kart_r := Rect2() ## test: son çizilen plaza hover kartı
var son_hover_kat_r := Rect2()  ## test: o kartın hizalandığı katın tam dikdörtgeni
var son_hover_baslik := ""      ## test: kart başlığı (mantıksal metin, "★ " önekli olabilir)

# ---------------------------------------------------------------- v9.6: ofis başlığında "✎ Düzenle" düğmesi
## Üç pencere düğmesinin (y 10–38) altında; başlık plakalarıyla kesişirse yalnız simge, yine kesişirse plakaların altına iner.
func _duzenle_dugme_r() -> Rect2:
	var r := Rect2(W - 104.0, 42.0, 96.0, 24.0)
	if _ofis != null and "_plaka_rect" in _ofis:
		var pr: Rect2 = (_ofis._plaka_rect as Rect2).grow(4.0)
		if r.intersects(pr):
			r = Rect2(W - 32.0, 42.0, 24.0, 24.0)
		if r.intersects(pr):
			r.position.y = pr.end.y + 2.0
	return r

func _duzenle_dugme_at(p: Vector2) -> bool:
	return gorunum == "ofis" and _plaza != null and not _menu_acik and not _lejant_acik and not _hosgeldin_acik and _duzenle_dugme_r().grow(2.0).has_point(p)

func _duzenle_dugme_ciz() -> void:
	var r := _duzenle_dugme_r()
	var hv := _dugme_hover == "duzenle"
	var bg := Color("3a4670") if hv else Yazi.KOYU
	Yazi.kutu(_ust, r, bg, 7.0, Color("9fb4ff") if hv else Color(1, 1, 1, 0.5), 1.5)
	if r.size.x > 40.0:
		Yazi.yaz_orta(_ust, Dil.t("✎ Düzenle"), r.get_center(), 12, Color.WHITE, bg)
	else:
		Yazi.yaz_orta(_ust, "✎", r.get_center(), 13, Color.WHITE, bg)

# ---------------------------------------------------------------- v9.6: hoş geldin kartı (ilk açılış)
const HOSGELDIN_SATIRLAR := [
	"Her kodlama oturumun bir kat.",   # dil: yok (kullanımda Dil.t)
	"Biri seni beklerse kehribar yanar.",   # dil: yok (kullanımda Dil.t)
	"Kata tıkla = ofis, kişiye tıkla = ayrıntı.",   # dil: yok (kullanımda Dil.t)
	"Sağ tık = düzenle. Kaybolursan: tepsi simgesi ya da ekranın sağ alt köşesi.",   # dil: yok (kullanımda Dil.t)
]
var hosgeldin_r := Rect2()   ## test: son çizilen kart dikdörtgeni

## Yalnız ilk açılışta; testte yalnız OFIS_HOSGELDIN=1 ise.
func _hosgeldin_gerek() -> bool:
	if hosgeldin_goruldu:
		return false
	if test:
		return OS.get_environment("OFIS_HOSGELDIN") == "1"
	return true

func _hosgeldin_ciz() -> void:
	var pw := 360.0
	var bw := pw - 44.0
	var satirlar: Array = []
	var govde_h := 0.0
	for m in HOSGELDIN_SATIRLAR:
		var sl: Array = Yazi.sar(Dil.t(String(m)), 13, bw - 16.0, 3)
		satirlar.append(sl)
		govde_h += sl.size() * Yazi.yuk(13) + 9.0
	var ph := 22.0 + Yazi.yuk(19) + 14.0 + govde_h + 8.0 + 36.0 + 20.0
	var r := Rect2(Vector2((W - pw) * 0.5, maxf(20.0, (H - ph) * 0.5 - 30.0)), Vector2(pw, ph))
	hosgeldin_r = r
	Yazi.kutu(_ust, r, Yazi.KAGIT, 12.0, Color("2a2433"), 2.0)
	var x := r.position.x + 22.0
	var y := r.position.y + 20.0
	Yazi.yaz(_ust, Dil.t("Overtime'a hoş geldin"), Vector2(x, y), 19, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	y += Yazi.yuk(19) + 14.0
	for sl in satirlar:
		Yazi.kutu(_ust, Rect2(x, y + Yazi.yuk(13) * 0.5 - 3.0, 6, 6), Color("c27a10"), 3.0)
		for li in (sl as Array).size():
			Yazi.yaz(_ust, String(sl[li]), Vector2(x + 16.0, y), 13, Yazi.KAGIT_YAZI, Yazi.KAGIT)
			y += Yazi.yuk(13)
		y += 9.0
	y += 8.0
	_hg_tamam_r = Rect2(x, y, 110.0, 36.0)
	_hg_lejant_r = Rect2(x + 122.0, y, bw - 122.0, 36.0)
	var h1 := _dugme_hover == "hg_tamam"
	var h2 := _dugme_hover == "hg_lejant"
	var b1 := Color("ffe27a") if h1 else Color("ffd23f")
	Yazi.kutu(_ust, _hg_tamam_r, b1, 8.0, Color("2a2433"), 1.5)
	Yazi.yaz_orta(_ust, Dil.t("Tamam"), _hg_tamam_r.get_center(), 14, Yazi.MUREKKEP, b1)
	var b2 := Color("3a4670") if h2 else Yazi.KOYU
	Yazi.kutu(_ust, _hg_lejant_r, b2, 8.0, Color(1, 1, 1, 0.5), 1.5)
	Yazi.yaz_orta(_ust, Dil.t("Nasıl okunur?"), _hg_lejant_r.get_center(), 14, Color.WHITE, b2)

# ---------------------------------------------------------------- kaydırma (çubuk, sürükleme, tuşlar)
## Düğme dizilimi [{kod, etiket, ikon, rect}]. Plazada beş ETİKETLİ düğme (Şerit, Bildirim, Sabitle, küçült, kapat);
## ofis/detayda yalnız simgeli üç düğme (başlık plakası ile çakışmasın).
const ET_SOL := 21.0       ## v10.7: etiketli düğme: yazı başlangıcı = simge alanı (eski 27); genişlik = ET_SOL + yazı + ET_SAG (eski 28+yazı+10)
const ET_SAG := 6.0        ## sağ iç boşluk (eski 10)
const ET_IKON_X := 11.0    ## simge merkezi (eski 15)
const DUGME_ARA := 3.0     ## düğmeler arası (eski 4)

func _dugmeler() -> Array:
	var liste: Array = []
	if _plaza == null:
		return liste
	var o: Vector2 = _plaza.dugme_konum() if gorunum == "plaza" else _ofis.dugme_konum()
	if gorunum == "plaza":
		var spec := [["serit", Dil.t("Şerit"), "serit"], ["bildirim", Dil.t("Bildirim"), "zil"], ["puantaj", Dil.t("Puantaj"), "cubuk"], ["ekip", Dil.t("Ekip"), "agac"], ["pin", Dil.t("Sabitle"), "pin"], ["min", "", "min"], ["x", "", "x"]]
		var gen: Array = []
		var top := 0.0
		# v10.2b: "Ekip" eklenince satır 420 px'e sığmayabilir (EN etiketleri daha uzun): sığana dek sırayla Sabitle, Şerit, Bildirim etiketsiz (yalnız simge; ipucu duruyor)
		var sira_at := ["pin", "serit", "bildirim"]
		while true:
			gen.clear()
			top = DUGME_ARA * (spec.size() - 1)
			for sp in spec:
				var w := BTN if String(sp[1]) == "" else ET_SOL + Yazi.olc(String(sp[1]), 13) + ET_SAG   # v10.7: dar iç boşluk (yazı 13 px kalır)
				gen.append(w)
				top += w
			if top <= W - 8.0 or sira_at.is_empty():
				break
			var at_kod: String = sira_at.pop_front()
			for sp in spec:
				if String(sp[0]) == at_kod:
					sp[1] = ""
		var x0 := clampf(o.x + 96.0 - top, 4.0, W - top - 4.0)
		var by := _dugme_satir_y(Rect2(x0, o.y, top, BTN))
		for i in spec.size():
			liste.append({"kod": spec[i][0], "etiket": spec[i][1], "ikon": spec[i][2], "rect": Rect2(Vector2(x0, by), Vector2(gen[i], BTN))})
			x0 += float(gen[i]) + DUGME_ARA
	else:
		for i in 3:
			var kod: String = ["min", "pin", "x"][i]
			liste.append({"kod": kod, "etiket": "", "ikon": kod, "rect": Rect2(o + Vector2(i * (BTN + 4.0), 0), Vector2(BTN, BTN))})
	return liste

var ipucu_rect := Rect2()   ## test: son çizilen düğme ipucu plakası

## v9.5: hover düğme sırası "OVERTIME" neon tabelasını örtmesin. Varsayılan konum neonla kesişiyorsa sıra neonun üstüne (sığmazsa altına) alınır.
func _dugme_satir_y(row: Rect2) -> float:
	var nr := Rect2()
	if _plaza != null and _plaza.has_method("tabela_rect"):
		nr = _plaza.tabela_rect()
	if nr.size.x <= 0.0:
		return row.position.y
	var yasak := nr.grow(6.0)
	if not row.intersects(yasak):
		return row.position.y
	var yu := yasak.position.y - BTN - 2.0
	if yu >= 4.0:
		return yu
	return minf(yasak.end.y + 2.0, H - BTN - 4.0)

func _dugme_satir_rect() -> Rect2:
	if gorunum != "plaza":
		return Rect2()
	var rr := Rect2()
	for d in _dugmeler():
		var r: Rect2 = d["rect"]
		rr = r if rr.size.x <= 0.0 else rr.merge(r)
	return rr

func _dugme_at(p: Vector2) -> String:
	if _dugme_goster <= 0.0:
		return ""
	for d in _dugmeler():
		if (d["rect"] as Rect2).grow(2).has_point(p):
			return String(d["kod"])
	return ""

func _ipucu_metni(kod: String) -> String:
	match kod:
		"serit": return Dil.t("Şerit modu: ekranın üstünde tek satır. Tam ekran oyunda bile görünür, tıklamayı geçirir.")
		"bildirim": return Dil.t("Yalnız bildirim: bina gizlenir; bir şey olunca köşede kart ve ses gelir.")
		"puantaj": return Dil.t("Puantaj: Mesai Defteri. Bugün, bu hafta, bu ay ekip kaç saat çalıştı, sen ne kadar, kim öne çıktı. Lobideki tabelaya da tıklayabilirsin.")
		"ekip": return Dil.t("Ekip: seçili katın üretim zinciri. Direktör, şeritler, işçiler ve arşiv bir ağaçta.")
		"pin": return Dil.t("Sabitle (hep üstte): açıkken bina diğer pencerelerin önünde kalır. Şu an: %s.") % (Dil.t("AÇIK") if hep_ustte else Dil.t("KAPALI"))
		"min": return Dil.t("Küçült: binayı gizler; menü çubuğu simgesinden veya sağ alt köşeden geri dönebilirsin.") if PlatformYol.mac() else Dil.t("Küçült: pencereyi görev çubuğuna indirir.")
		"x": return Dil.t("Kapat: Overtime uygulamasından çıkar.")
	return ""

# ---------------------------------------------------------------- üst katman
func _ust_ciz() -> void:
	if gorunum != "plaza" and gorunum != "duzenle":   # düzenle panelinin kendi "‹ Geri" düğmesi var (ofis_duzenle.gd)
		Yazi.kutu(_ust, _geri_r, Yazi.KOYU, 8.0, Color("9fb4ff") if _dugme_hover == "geri" else Color(1, 1, 1, 0.25), 1.5)
		Yazi.ikon(_ust, "geri", _geri_r.position + Vector2(15, 15), 6.0, Color("cfe0ff"))
		Yazi.yaz(_ust, Dil.t("Geri"), _geri_r.position + Vector2(26, 5), 14, Color.WHITE, Yazi.KOYU)
	if gorunum == "ofis" and not _menu_acik and not _lejant_acik and not _hosgeldin_acik:
		_duzenle_dugme_ciz()
	if _dugme_goster > 0.0 and not _menu_acik and not _lejant_acik and not _hosgeldin_acik:
		var liste := _dugmeler()
		for d in liste:
			var r: Rect2 = d["rect"]
			var kod := String(d["kod"])
			var hv: bool = _dugme_hover == kod
			var bg := Color("c0392b") if (kod == "x" and hv) else (Color("3a4670") if hv else Yazi.KOYU)
			var ic := Color.WHITE
			var kenar := Color(1, 1, 1, 0.5)
			if kod == "pin" and hep_ustte:
				bg = Color("ffe27a") if hv else Color("ffd23f")
				ic = Yazi.MUREKKEP
				kenar = Color("fff1a8")
			Yazi.kutu(_ust, r, bg, 7.0, kenar, 1.5)
			var et := String(d["etiket"])
			if et == "":
				Yazi.ikon(_ust, String(d["ikon"]), r.get_center(), 6.5, ic, bg)
			else:
				Yazi.ikon(_ust, String(d["ikon"]), r.position + Vector2(ET_IKON_X, BTN * 0.5), 6.0, ic, bg)
				Yazi.yaz(_ust, et, r.position + Vector2(ET_SOL, (BTN - Yazi.yuk(13)) * 0.5), 13, ic, bg)
		if _dugme_hover in ["serit", "bildirim", "puantaj", "ekip", "pin", "min", "x"]:
			_ipucu_ciz(liste)
	son_hover_kart_r = Rect2()
	son_hover_kat_r = Rect2()
	son_hover_baslik = ""
	if not _hedef.is_empty() and not _menu_acik and not _lejant_acik and not _hosgeldin_acik \
			and (gorunum != "plaza" or float(Time.get_ticks_msec() - _hedef_t0) >= hover_gecikme_sn * 1000.0):
		_kart_ciz(_hedef)
	if _lejant_acik:
		_lejant_ciz()
	if _hosgeldin_acik:
		_hosgeldin_ciz()
	if _menu_acik:
		_menu_ciz()
	if gorunum == "plaza" and _hata_metni != "" and (_veri.get("floors", []) as Array).is_empty():
		pass
	if konfeti_aktif():
		_konfeti_ciz()

## Düğme ipucu: düğmenin altında koyu plaka (başlık + açıklama).
func _ipucu_ciz(liste: Array) -> void:
	for d in liste:
		if String(d["kod"]) != _dugme_hover:
			continue
		var r: Rect2 = d["rect"]
		var metin := _ipucu_metni(_dugme_hover)
		var kok := metin.split(":", true, 1)
		var baslik := String(kok[0])
		var govde := String(kok[1]).strip_edges() if kok.size() > 1 else ""
		var satirlar: Array = Yazi.sar(govde, 12, 214.0, 4)
		var bw := Yazi.olc(baslik, 13)
		for l in satirlar:
			bw = maxf(bw, Yazi.olc(String(l), 12))
		var cw := bw + 20.0
		var ch := 10.0 + Yazi.yuk(13) + 3.0 + satirlar.size() * Yazi.yuk(12) + 9.0
		var pos := Vector2(clampf(r.get_center().x - cw * 0.5, 4.0, W - cw - 4.0), r.end.y + 8.0)
		if pos.y + ch > H - 4.0:
			pos.y = r.position.y - ch - 8.0
		# v9.5: ipucu neon tabelayı örtmesin: düğmenin altı → üstü → neonun altı sırasıyla ilk uygun yer
		var nr := Rect2()
		if _plaza != null and gorunum == "plaza" and _plaza.has_method("tabela_rect"):
			nr = _plaza.tabela_rect().grow(4.0)
		if nr.size.x > 0.0 and Rect2(pos, Vector2(cw, ch)).intersects(nr):
			for ay in [r.position.y - ch - 8.0, nr.end.y + 4.0, r.end.y + 8.0]:
				var ar := Rect2(Vector2(pos.x, ay), Vector2(cw, ch))
				if ay >= 4.0 and ar.end.y <= H - 4.0 and not ar.intersects(nr):
					pos.y = ay
					break
		ipucu_rect = Rect2(pos, Vector2(cw, ch))
		Yazi.kutu(_ust, Rect2(pos, Vector2(cw, ch)), Yazi.KOYU, 8.0, Color("ffd24a"), 1.5)
		var y := pos.y + 8.0
		Yazi.yaz(_ust, baslik, Vector2(pos.x + 10, y), 13, Color("ffd24a"), Yazi.KOYU)
		y += Yazi.yuk(13) + 3.0
		for l in satirlar:
			Yazi.yaz(_ust, String(l), Vector2(pos.x + 10, y), 12, Color("f2f4fa"), Yazi.KOYU)
			y += Yazi.yuk(12)
		return

func _menu_ciz() -> void:
	var mh := _menu_ogeler.size() * MENU_SATIR + 12.0
	Yazi.kutu(_ust, Rect2(_menu_pos, Vector2(MENU_W, mh)), Yazi.KOYU, 8.0, Color(1, 1, 1, 0.35), 1.5)
	for i in _menu_ogeler.size():
		var o: Dictionary = _menu_ogeler[i]
		var r: Rect2 = o["rect"]
		var bg := Yazi.KOYU
		if i == _menu_hover:
			bg = Color("34406a")
			Yazi.kutu(_ust, r, bg, 5.0)
		if o.get("baslik", false):
			Yazi.yaz(_ust, String(o["ad"]), r.position + Vector2(10, 7), 12, Color(1, 1, 1, 0.55), bg)
			continue
		Yazi.yaz(_ust, String(o["ad"]), r.position + Vector2(10, 5), 14, Color.WHITE, bg)
		if o.get("kutu", false) or o.has("secili"):
			var on: bool = hep_ustte if o.get("kutu", false) else bool(o["secili"])
			var k := Rect2(r.end.x - 26, r.position.y + 7, 16, 16)
			Yazi.kutu(_ust, k, Color("ffd23f") if on else Color(0, 0, 0, 0), 4.0, Color.WHITE, 1.5)
			if on:
				Yazi.ikon(_ust, "tik", k.get_center(), 5.0, Yazi.MUREKKEP)

# Hover kartı: her çizimde güncel veriden çözülür (bayatlamaz).
func _kart_ciz(h: Dictionary) -> void:
	var now := float(_veri.get("now", 0.0))
	var tip := String(h.get("tip", ""))
	var satirlar: Array = []   # {m, px, renk}
	var baslik := ""
	var rozet := ""
	var durum := ""
	var yildiz := false
	var plaza_kart := gorunum == "plaza" and _plaza != null   # v10.1: yalnız plaza görünümünde kat dikdörtgenine göre yerleşir
	var sar_w := 220.0 if plaza_kart else 230.0
	var m: Dictionary = {}
	var w: Dictionary = {}
	if tip == "kisi":
		m = _mudur_bul(String(h.get("mid", "")))
		if String(h.get("wid", "")) != "":
			for x in m.get("workers", []):
				if String(x.get("id", "")) == String(h["wid"]):
					w = x
	if not w.is_empty():
		baslik = String(w.get("ad", "")) if String(w.get("ad", "")) != "" else Sprites.unvan(String(w.get("type", "")))
		rozet = String(w.get("model", ""))
		durum = String(w.get("state", "done"))
		if String(w.get("ad", "")) != "":
			satirlar.append({"m": Sprites.unvan(String(w.get("type", ""))), "px": 11, "renk": Color("ffd24a")})
		for l in Yazi.sar(Yazi.duz(String(w.get("desc", ""))), 12, sar_w, 2):
			satirlar.append({"m": l, "px": 12, "renk": Color("f2f4fa")})
		var started := float(w.get("started", now))
		var dur := (now - started) if durum == "working" else (float(w.get("last_active", now)) - started)
		var lt := Serit.arac_fiil(String(w.get("last_tool", "")), String(w.get("type", "")))
		satirlar.append({"m": Dil.t("%s · %d araç · %s") % [Detay.fmt_dur(dur), int(w.get("tool_count", 0)), lt if lt != "" else "—"], "px": 11, "renk": Color("b8c2dc")})
	elif not m.is_empty():
		baslik = "%s · %s" % [String(m.get("ad", "")), String(m.get("rol", Dil.t("Müdür")))] if String(m.get("ad", "")) != "" else Dil.t("Müdür")
		yildiz = bool(m.get("direktor", false))   # v10.1: "★ Ada · Studio Director"; rozet = müdür modeli (Fable: mor)
		rozet = String(m.get("model", ""))
		durum = String(m.get("state", "idle"))
		for l in Yazi.sar(Yazi.duz(String(m.get("title", ""))), 12, sar_w, 2):
			satirlar.append({"m": l, "px": 12, "renk": Color("f2f4fa")})
		satirlar.append({"m": Dil.t("Son hareket %s önce") % Detay.fmt_dur(now - float(m.get("last_active", now))), "px": 11, "renk": Color("b8c2dc")})
		var ct := String(m.get("current_step", ""))
		if ct != "":
			satirlar.append({"m": Dil.t("Adım: ") + Yazi.duz(ct), "px": 11, "renk": Color("b8c2dc")})
	elif tip == "kat":
		var f := _floor_bul(String(h.get("kat_key", "")))
		if f.is_empty():
			return
		baslik = String(f.get("name", ""))
		var s := Detay.kat_sayilari(f)
		if plaza_kart:   # v10.1: kompakt tek satır (sayılar + ok); tıklama ipucu satırı kalktı
			satirlar.append({"m": Dil.t("%d oturum · %d çalışıyor · %d işçi") % [s["oturum"], s["calisan"], s["isci"]] + " ›", "px": 12, "renk": Color("f2f4fa")})
		else:
			satirlar.append({"m": Dil.t("%d oturum · %d çalışıyor · %d işçi") % [s["oturum"], s["calisan"], s["isci"]], "px": 12, "renk": Color("f2f4fa")})
		if s["bekleyen"] > 0:
			satirlar.append({"m": Dil.t("%d oturum seni bekliyor") % s["bekleyen"], "px": 12, "renk": Color("ffd23f")})
		if not plaza_kart:
			satirlar.append({"m": Dil.t("Tıkla: ofisi aç"), "px": 11, "renk": Color("b8c2dc")})
	else:
		return
	var px_b := 13
	var star_w := 15.0 if yildiz else 0.0   # fontta ★ yok: vektör yıldız çizilir, başlık metni yıldızsız
	var cw := 252.0
	if plaza_kart:   # v10.1: içeriğe göre dar, en fazla 240 px
		var gen := star_w + Yazi.olc(baslik, px_b) + (8.0 + Yazi.olc(rozet.capitalize(), 11) + 10.0 if rozet != "" else 0.0)
		for s0 in satirlar:
			gen = maxf(gen, Yazi.olc(String(s0["m"]), int(s0["px"])))
		cw = clampf(gen + 20.0, 150.0, 240.0)
	var ch := 10.0 + Yazi.yuk(px_b) + 4.0
	if durum != "":
		ch += Yazi.yuk(12) + 8.0
	for s in satirlar:
		ch += Yazi.yuk(int(s["px"])) + 1.0
	ch += 8.0
	var pos := Vector2.ZERO
	if plaza_kart:
		# v10.1: kart hover'lı katın dikdörtgeniyle ASLA kesişmez; imleci takip etmez. Katın üst kenarının 4 px üstü (sol kenar kat plakasıyla hizalı),
		# yer yoksa katın altı. Kişi kartında x kişinin hizasında. Ekrana sığdırılır (yalnız x; y kat dışında kalacak biçimde seçilir).
		var kkey := String(h.get("kat_key", ""))
		var kr: Rect2 = _plaza.kat_rect_tam(kkey)
		var x0 := kr.position.x
		if tip == "kisi" and h.has("rect"):
			x0 = (h["rect"] as Rect2).get_center().x - cw * 0.5
		else:
			var pr: Rect2 = _plaza.plaka_rect(kkey)
			if pr.size.x > 0.0:
				x0 = pr.position.x
		var ust_y := kr.position.y - 4.0 - ch
		var alt_y2 := kr.end.y + 4.0
		var y0 := ust_y
		if ust_y < 4.0:
			if alt_y2 + ch <= H - 4.0:
				y0 = alt_y2
			else:
				y0 = clampf(ust_y, 4.0, H - ch - 4.0)   # ikisi de sığmıyor (olağan dışı küçük pencere): ekrana sığdır
		pos = Vector2(clampf(x0, 4.0, W - cw - 4.0), y0)
		son_hover_kat_r = kr
	else:
		var ap: Vector2 = h.get("nokta", _mouse)
		pos = Vector2(ap.x - cw * 0.5, ap.y - ch - 18.0)
		if pos.y < 46.0:
			var alt_y: float = (h["rect"] as Rect2).end.y if h.has("rect") else ap.y + 40.0
			pos.y = alt_y + 12.0
		pos.x = clampf(pos.x, 4.0, W - cw - 4.0)
		pos.y = clampf(pos.y, 4.0, H - ch - 4.0)
	var kenar := Color("ffd24a") if tip == "kat" else Color("9fb0d8")
	Yazi.kutu(_ust, Rect2(pos, Vector2(cw, ch)), Yazi.KOYU, 8.0, kenar, 1.5)
	son_hover_kart_r = Rect2(pos, Vector2(cw, ch))
	son_hover_baslik = ("★ " if yildiz else "") + baslik
	var y := pos.y + 8.0
	if yildiz:
		Yazi.ikon(_ust, "yildiz", Vector2(pos.x + 10 + 5.5, y + Yazi.yuk(px_b) * 0.5), 5.5, Color("f2c14e"), Yazi.KOYU)
	var bw := star_w + Yazi.yaz(_ust, baslik, Vector2(pos.x + 10 + star_w, y), px_b, Color("ffd24a"), Yazi.KOYU, cw - 20.0 - star_w)
	if rozet != "":
		var rc: Color = Modeller.MODEL_RENK.get(rozet, Color("9aa0ad"))
		Yazi.plaka(_ust, rozet.capitalize(), Vector2(pos.x + 10 + bw + 8, y + 1), 11, Yazi.yazi_rengi(rc), rc, Vector2(5, 0), 4.0)
	y += Yazi.yuk(px_b) + 4.0
	if durum != "":
		var cp := Yazi.cip(_ust, durum, Vector2(pos.x + 10, y), 12)
		var prov := String(w.get("provider", m.get("provider", "claude"))) if not w.is_empty() else String(m.get("provider", "claude"))
		if prov != "" and pos.x + 10 + cp.size.x + 64.0 <= pos.x + cw - 8.0:
			Yazi.saglayici_rozeti(_ust, prov, Vector2(cp.end.x + 6.0, y + 1.0), 11, false)
		y += Yazi.yuk(12) + 8.0
	for s in satirlar:
		Yazi.yaz(_ust, String(s["m"]), Vector2(pos.x + 10, y), int(s["px"]), s["renk"], Yazi.KOYU, cw - 20.0)
		y += Yazi.yuk(int(s["px"])) + 1.0

var lejant_alt_y := 0.0   ## test: lejant içeriğinin son satırının alt kenarı (kart sınırı r.end.y - 30)
var lejant_metin_r: Array = []   ## test: "Kat plakasında" açıklama bloklarının dikdörtgenleri (kesişmemeli, kart içinde) # dil: yok (yorum)

func _lejant_ciz() -> void:
	var r := Rect2(Vector2(14, 10), Vector2(392, 640))
	lejant_metin_r.clear()
	Yazi.kutu(_ust, r, Yazi.KAGIT, 12.0, Color("2a2433"), 2.0)
	Yazi.yaz(_ust, Dil.t("Overtime: bu bina ne anlatıyor?"), r.position + Vector2(18, 12), 18, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	var x := r.position.x + 18.0
	var y := r.position.y + 42.0
	var bw := r.size.x - 36.0
	var baslik_renk := Color("5a4a6a")
	var aciklama := {
		"working": Dil.t("Oturum ya da işçi çalışıyor."),
		"delegating": Dil.t("Müdür işçileri bekliyor."),
		"waiting": Dil.t("Soru sordu, cevabını bekliyor."),
		"idle": Dil.t("İş bitti, oturum boşta."),
		"stale": Dil.t("İşçi bir süredir yanıt vermedi."),
		"away": Dil.t("Uzun süredir hareket yok."),
	}
	for d in ["waiting", "working", "delegating", "idle", "stale", "away"]:
		Yazi.cip(_ust, d, Vector2(x, y), 12)
		var dl: Array = Yazi.sar(String(aciklama[d]), 12, bw - 142.0, 1)
		for li in dl.size():
			Yazi.yaz(_ust, String(dl[li]), Vector2(x + 142.0, y + float(li) * Yazi.yuk(12) - (Yazi.yuk(12) * 0.5 if dl.size() > 1 else 0.0) + 1.0), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
		y += 25.0
	# v9.5: kat plakasını okumak (simgeler, bekleme yaşı, arka plan, z, bağlam halkası)
	y += 3.0
	Yazi.yaz(_ust, Dil.t("Kat plakasında"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 3.0
	var sol_w := 100.0
	var tx := x + sol_w + 6.0
	var tw := bw - sol_w - 6.0
	# 1) kat simgeleri: altı şekil
	var sk := [Color("c0392b"), Color("2f7fd0"), Color("2f9e6a"), Color("8a5a2b"), Color("c27a10"), Color("b0408a")]
	for i in 6:
		PlazaP.logo_ciz(_ust, [0, 1, 2, 3, 4, 5][i], Vector2(x + 8.0 + i * 16.0, y + 10.0), 5.0, sk[i])
	y += _lejant_satir(tx, y, tw, Dil.t("Kat simgesi + renk = şirket."))
	# 2) bekleme yaşı
	var br := Rect2(Vector2(x, y + 2.0), Vector2(_lejant_rozet_w(Dil.t("14 dk")), Yazi.yuk(11) + 4.0))
	Yazi.kutu(_ust, br, Bekleme.KEHRIBAR_KOYU, 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	Yazi.ikon(_ust, "kum", br.position + Vector2(12.0, br.size.y * 0.5), 4.4, Yazi.yazi_rengi(Bekleme.KEHRIBAR_KOYU), Bekleme.KEHRIBAR_KOYU)
	Yazi.yaz(_ust, Dil.t("14 dk"), br.position + Vector2(21.0, 2.0), 11, Yazi.yazi_rengi(Bekleme.KEHRIBAR_KOYU), Bekleme.KEHRIBAR_KOYU)
	y += _lejant_satir(tx, y, tw, Dil.t("Kum saati = seni bu kadar süredir bekliyor (2 · 14 dk = 2 oturum, en eskisi)."))
	# 3) arka plan
	var ar := Rect2(Vector2(x, y + 2.0), Vector2(_lejant_rozet_w(Dil.t("arka plan")), Yazi.yuk(11) + 4.0))
	var ab := Color("9fb0d0")
	Yazi.kutu(_ust, ar, ab, 5.0, Color(0.1, 0.1, 0.15, 0.9), 1.0)
	_plaza._cark_ciz(_ust, ar.position + Vector2(12.0, ar.size.y * 0.5), 5.0, Yazi.yazi_rengi(ab))
	Yazi.yaz(_ust, Dil.t("arka plan"), ar.position + Vector2(21.0, 2.0), 11, Yazi.yazi_rengi(ab), ab)
	y += _lejant_satir(tx, y, tw, Dil.t("arka plan = komut arka planda çalışıyor."))
	# 4) z
	var zr := Rect2(Vector2(x + 2.0, y + 1.0), Vector2(18, 18))
	Yazi.kutu(_ust, zr, Yazi.KOYU, 5.0, Color(1, 1, 1, 0.5), 1.0)
	Yazi.ikon(_ust, "z", zr.get_center(), 3.8, Color("cfe0ff"))
	y += _lejant_satir(tx, y, tw, Dil.t("Z = uzun süredir yanıt yok, takılmış olabilir."))
	# 5) bağlam halkası: üç seviye
	var hk := [{"oran": 0.3, "seviye": "normal"}, {"oran": 0.7, "seviye": "uyari"}, {"oran": 0.95, "seviye": "devir"}]
	for i in 3:
		Bekleme.halka_ciz(_ust, Vector2(x + 10.0 + i * 26.0, y + 10.0), 8.0, hk[i], 3.0)
	y += _lejant_satir(tx, y, tw, Dil.t("halka = bağlam doluluğu. Sarı ≈300k, turuncu ≈400k: yeni oturum öner."))
	# v8: ofis yoğunluğu (bina ve şerit)
	Yazi.yaz(_ust, Dil.t("Ofis yoğunluğu (bina, ofis içi, şerit)"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 3.0
	var seviye_ad := {
		"sakin": [Dil.t("sakin"), Dil.t("pencereler loş, çatıda kuş, herkes kahvede"), Color("cfd8ec")],
		"normal": [Dil.t("normal"), Dil.t("çalışan katların ışığı yanık"), Color("9fe3b5")],
		"yogun": [Dil.t("yoğun"), Dil.t("katlardan tık parçacıkları, masada kupalar"), Color("ffe27a")],
		"haldir": [Dil.t("haldır huldur"), Dil.t("BUSY! neonu, yanıp sönen anten, Pip koşar"), Color("ffa58a")],
	}
	for sv in ["sakin", "normal", "yogun", "haldir"]:
		var sd: Array = seviye_ad[sv]
		var pl := Yazi.plaka(_ust, String(sd[0]), Vector2(x, y), 12, Yazi.MUREKKEP, sd[2], Vector2(7, 1), 8.0)
		Yazi.yaz(_ust, String(sd[1]), Vector2(x + 104, y + 1), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT, r.end.x - x - 104.0 - 12.0)
		y += pl.size.y + 3.0
	y += 3.0
	Yazi.yaz(_ust, Dil.t("Puantaj (Mesai Defteri)"), Vector2(x, y), 13, baslik_renk, Yazi.KAGIT)
	y += Yazi.yuk(13) + 1.0
	for l in Yazi.sar(Dil.t("Ekip saatleri (≈): düğme, sağ tık, lobi tabelası, tepsi."), 12, bw, 1):
		Yazi.yaz(_ust, String(l), Vector2(x, y), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
		y += Yazi.yuk(12)
	y += 5.0
	for metin in [Dil.t("Kişiye tıkla: detay · Kata tıkla: ofis · Esc: geri · Sağ tık: menü · Sürükle: taşı · Modlar: binanın üstüne gel.")]:
		for l in Yazi.sar(String(metin), 12, bw, 3):
			Yazi.yaz(_ust, String(l), Vector2(x, y), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
			y += Yazi.yuk(12)
		y += 3.0
	lejant_alt_y = y
	Yazi.yaz(_ust, Dil.t("Kapatmak için tıkla"), Vector2(x, r.end.y - 26), 12, baslik_renk, Yazi.KAGIT)

func _lejant_rozet_w(metin: String) -> float:
	return 6.0 + 12.0 + 3.0 + Yazi.olc(metin, 11) + 6.0

## Lejant satırı açıklaması: rozetle üstten hizalı; satır yüksekliği sarılmış satır sayısına göre (en az 33 px). Dönüş: satır yüksekliği.
func _lejant_satir(tx: float, y: float, tw: float, metin: String) -> float:
	var sl: Array = Yazi.sar(metin, 12, tw, 3)
	for li in sl.size():
		Yazi.yaz(_ust, String(sl[li]), Vector2(tx, y + 3.0 + float(li) * Yazi.yuk(12)), 12, Yazi.KAGIT_YAZI, Yazi.KAGIT)
	lejant_metin_r.append(Rect2(tx, y + 3.0, tw, float(sl.size()) * Yazi.yuk(12)))
	return maxf(33.0, float(sl.size()) * Yazi.yuk(12) + 8.0)
